# =============================================================================
# 10_estimate_hesitancy_bias.R
# Compute HB state-level hesitancy estimates WITH bias correction
# G1i (represented groups): observed data with survey weights
# G2i (unrepresented groups): MRP (biased model parameters) + bias correction
# Requires: output/stanfit_bias.rds, output/MRP_df.rds, data files, output from 03
# Creates: output/hes_withBias_by_states.rds
# Paper reference: Table 4.7 (HB with bias correction column), Figure 4.3
# =============================================================================

library(rstan)
library(future.apply)
library(progressr)
library(dplyr)
library(tidyr)

# Load fitted bias model and data
stanfit_bias <- readRDS("output/stanfit_bias.rds")
uas_wave16 <- read.csv("data/uas_wave16.csv")
group_pops_weights <- read.csv("data/group_pops_weights.csv") %>% select(-any_of("X"))
representation_df <- read.csv("data/representation_df.csv") %>% select(-any_of("X"))
represented_df <- read.csv("data/represented_df.csv") %>% select(-any_of("X"))
represented_in_others_df <- read.csv("data/represented_in_others_df.csv") %>% select(-any_of("X"))
MRP_df <- readRDS("output/MRP_df.rds")

# Extract posterior draws
biased_params <- list(
  a_biased = rstan::extract(stanfit_bias, pars = "a_biased")$a_biased,
  v_biased = rstan::extract(stanfit_bias, pars = "v_biased")$v_biased,
  u_biased = rstan::extract(stanfit_bias, pars = "u_biased")$u_biased,
  b_biased = rstan::extract(stanfit_bias, pars = "b_biased")$b_biased,
  c_biased = rstan::extract(stanfit_bias, pars = "c_biased")$c_biased,
  bias = rstan::extract(stanfit_bias, pars = "bias")$bias,
  theta_true = rstan::extract(stanfit_bias, pars = "theta_true")$theta_true
)

n_draws <- dim(biased_params$theta_true)[1]
rm(stanfit_bias)
options(future.globals.maxSize = 4 * 1024^3)

# Set up individual-level data
this_df <- uas_wave16 %>%
  select(race, hisplatino, gender, age_cat, final_weight, State) %>%
  mutate(rhga = paste(race, hisplatino, gender, age_cat, sep = "_")) %>%
  merge(group_pops_weights) %>%
  merge(representation_df)

# Pre-expand weights_string into individual rows with index back to this_df
this_df$orig_row <- seq_len(nrow(this_df))

this_df_expanded <- this_df %>%
  select(orig_row, State, rhga, weights_string) %>%
  separate_rows(weights_string, sep = ",") %>%
  mutate(wt = as.numeric(weights_string)) %>%
  select(-weights_string)

# Pre-compute per-state-rhga weight totals (constant across draws)
expanded_wt_totals <- this_df_expanded %>%
  group_by(State, rhga) %>%
  summarise(total_wt = sum(wt), .groups = "drop")

# Pre-compute global weight totals per rhga (for leave-one-state-out)
global_wt_by_rhga <- this_df_expanded %>%
  group_by(rhga) %>%
  summarise(global_wt = sum(wt), .groups = "drop")

state_wt_by_rhga <- expanded_wt_totals  # already has State, rhga, total_wt

# Set up parallel backend (leave 4 cores free for OS/other processes)
handlers(global = TRUE)
handlers("progress")

# Parallelized loop over MCMC draws
plan(multisession, workers = max(1, parallel::detectCores() - 4))

results_list <- with_progress({
  p <- progressor(steps = n_draws)

  future_lapply(1:n_draws, function(k) {
    p()

    # Hesitancy and bias for this draw
    hes_values <- 1 - biased_params$theta_true[k, ]
    bias_values <- -biased_params$bias[k, ]  # Invert sign for hesitancy

    # Map to expanded rows via orig_row index
    this_df_expanded_k <- this_df_expanded %>%
      mutate(hes_true = hes_values[orig_row],
             bias_hes = bias_values[orig_row])

    # --- G1i: represented groups ---

    # Weighted hesitancy and bias per state-group cell
    cell_stats <- this_df_expanded_k %>%
      group_by(State, rhga) %>%
      summarise(wt_hes = sum(wt * hes_true),
                wt_bias = sum(wt * bias_hes),
                .groups = "drop") %>%
      left_join(expanded_wt_totals, by = c("State", "rhga")) %>%
      mutate(hes = wt_hes / total_wt,
             bias = wt_bias / total_wt)

    cell_stats_represented <- merge(cell_stats, represented_df)

    trial_i1 <- cell_stats_represented %>%
      group_by(State) %>%
      summarise(theta_i1 = sum(b_rep * hes),
                bias_i1 = sum(b_rep * bias),
                .groups = "drop") %>%
      merge(representation_df)

    # --- G2i: unrepresented groups ---

    # Part A: MRP estimate using biased model parameters
    MRP_df_k <- MRP_df %>%
      mutate(
        a_biased_k = biased_params$a_biased[k, bc],
        v_biased_k = biased_params$v_biased[k, State],
        u_biased_k = biased_params$u_biased[k, State_bc],
        b_biased_k1 = biased_params$b_biased[k, 1],
        b_biased_k2 = biased_params$b_biased[k, 2],
        c_biased_k = biased_params$c_biased[k, gender]
      ) %>%
      mutate(hes_G2i_biased = {
        linear_pred <- a_biased_k + v_biased_k + u_biased_k +
          age * c_biased_k + est_C1 * b_biased_k1 + rep_percent * b_biased_k2
        1 - plogis(linear_pred)
      })

    trial_i2_mrp <- MRP_df_k %>%
      group_by(State) %>%
      summarise(theta_i2_mrp = sum(group_pop * hes_G2i_biased) / sum(group_pop),
                .groups = "drop")

    # Part B: Bias correction for G2i (leave-one-state-out)
    global_wt_bias <- this_df_expanded_k %>%
      group_by(rhga) %>%
      summarise(global_wt_bias = sum(wt * bias_hes), .groups = "drop")

    state_wt_bias <- this_df_expanded_k %>%
      group_by(State, rhga) %>%
      summarise(state_wt_bias = sum(wt * bias_hes), .groups = "drop")

    rep_in_others_try <- represented_in_others_df %>%
      left_join(global_wt_bias, by = "rhga") %>%
      left_join(global_wt_by_rhga, by = "rhga") %>%
      left_join(state_wt_bias, by = c("State", "rhga")) %>%
      left_join(state_wt_by_rhga, by = c("State", "rhga"))

    rep_in_others_try <- rep_in_others_try %>%
      mutate(
        state_wt_bias = ifelse(is.na(state_wt_bias), 0, state_wt_bias),
        total_wt = ifelse(is.na(total_wt), 0, total_wt)
      )

    rep_in_others_try <- rep_in_others_try %>%
      mutate(
        remaining_wt = global_wt - total_wt,
        bias_correction = ifelse(remaining_wt > 0,
                                  (global_wt_bias - state_wt_bias) / remaining_wt,
                                  NA_real_)
      )

    trial_i2_bias <- rep_in_others_try %>%
      group_by(State) %>%
      summarise(bias_i2 = sum(b_repinothers * bias_correction, na.rm = TRUE),
                .groups = "drop")

    # Combine MRP + bias correction for G2i
    trial_i2 <- tibble(trial_i2_bias,
                        trial_i2_mrp %>% select(theta_i2_mrp)) %>%
      mutate(theta_i2 = theta_i2_mrp + bias_i2)

    # --- Final: combine G1i and G2i ---
    trial_theta <- merge(trial_i1, trial_i2) %>%
      mutate(
        final_hes = a_i1 * theta_i1 + a_i2 * theta_i2,
        final_bias = a_i1 * bias_i1 + a_i2 * bias_i2
      )

    return(list(
      final_hes = trial_theta$final_hes,
      final_bias = trial_theta$final_bias
    ))
  })
})

# Combine results
hesitancy_draws <- do.call(cbind, lapply(results_list, function(x) x$final_hes))
bias_draws <- do.call(cbind, lapply(results_list, function(x) x$final_bias))

# Final state-level hesitancy estimates (with bias correction)
hes_withBias_by_states <- tibble(
  State = representation_df$State,
  estimate = rowMeans(hesitancy_draws),
  bias_correction = rowMeans(bias_draws),
  sd = apply(hesitancy_draws, 1, sd),
  x97.5 = apply(hesitancy_draws, 1, quantile, 0.975),
  x2.5 = apply(hesitancy_draws, 1, quantile, 0.025)
)

saveRDS(hes_withBias_by_states, "output/hes_withBias_by_states.rds")
