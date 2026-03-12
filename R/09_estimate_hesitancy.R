# =============================================================================
# 09_estimate_hesitancy.R
# Compute HB state-level hesitancy estimates WITHOUT bias correction
# Requires: output/stanfit_bias.rds, data files, output from 03
# Creates: output/hes_woBias_by_states.rds
# Paper reference: Table 4.7 (HB w/o bias correction column)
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

# Extract theta_true posterior samples then free stanfit from memory
theta_true_draws <- rstan::extract(stanfit_bias, pars = "theta_true")$theta_true
n_draws <- dim(theta_true_draws)[1]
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

# Pre-compute per-state-rhga weight totals (constant across MCMC draws)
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

state_hesitancy_list <- with_progress({
  p <- progressor(steps = n_draws)

  future_lapply(1:n_draws, function(k) {
    p()

    # Hesitancy for this draw (one value per observation in this_df)
    hes_values <- 1 - theta_true_draws[k, ]

    # Map hesitancy to each expanded row via orig_row index
    this_df_expanded_k <- this_df_expanded %>%
      mutate(hes_true = hes_values[orig_row])

    # --- theta_i1: represented groups (G1i) ---

    # Weighted hesitancy per state-group cell
    cell_hes <- this_df_expanded_k %>%
      group_by(State, rhga) %>%
      summarise(wt_hes = sum(wt * hes_true), .groups = "drop") %>%
      left_join(expanded_wt_totals, by = c("State", "rhga")) %>%
      mutate(hes = wt_hes / total_wt)

    cell_hes_represented <- merge(cell_hes, represented_df)

    trial_theta_i1 <- cell_hes_represented %>%
      group_by(State) %>%
      summarise(theta_i1 = sum(b_rep * hes), .groups = "drop") %>%
      merge(representation_df)

    # --- theta_i2: groups represented in other states (G2i) ---
    # Leave-one-state-out via pre-aggregated totals

    # Global weighted hesitancy per rhga
    global_wt_hes <- this_df_expanded_k %>%
      group_by(rhga) %>%
      summarise(global_wt_hes = sum(wt * hes_true), .groups = "drop")

    # Per-state weighted hesitancy per rhga
    state_wt_hes <- this_df_expanded_k %>%
      group_by(State, rhga) %>%
      summarise(state_wt_hes = sum(wt * hes_true), .groups = "drop")

    # Join onto represented_in_others_df
    rep_in_others_try <- represented_in_others_df %>%
      left_join(global_wt_hes, by = "rhga") %>%
      left_join(global_wt_by_rhga, by = "rhga") %>%
      left_join(state_wt_hes, by = c("State", "rhga")) %>%
      left_join(state_wt_by_rhga, by = c("State", "rhga"))

    # Replace NAs with 0 (state has no observations for this rhga)
    rep_in_others_try <- rep_in_others_try %>%
      mutate(
        state_wt_hes = ifelse(is.na(state_wt_hes), 0, state_wt_hes),
        total_wt = ifelse(is.na(total_wt), 0, total_wt)
      )

    # Leave-one-state-out weighted mean
    rep_in_others_try <- rep_in_others_try %>%
      mutate(
        remaining_wt = global_wt - total_wt,
        hes = ifelse(remaining_wt > 0,
                      (global_wt_hes - state_wt_hes) / remaining_wt,
                      NA_real_)
      )

    trial_theta_i2 <- rep_in_others_try %>%
      group_by(State) %>%
      summarise(theta_i2 = sum(b_repinothers * hes, na.rm = TRUE), .groups = "drop") %>%
      merge(representation_df)

    # Final estimate: a_i1 * theta_i1 + a_i2 * theta_i2
    trial_theta <- merge(trial_theta_i1, trial_theta_i2) %>%
      mutate(final_hes = a_i1 * theta_i1 + a_i2 * theta_i2)

    return(trial_theta$final_hes)
  })
})

# Combine results
state_hesitancy_draws <- do.call(cbind, state_hesitancy_list)
state_hesitancy_df <- data.frame(State = representation_df$State, state_hesitancy_draws)

# Final state-level hesitancy estimates (w/o bias correction)
hes_woBias_by_states <- tibble(
  State = state_hesitancy_df$State,
  estimate = rowMeans(state_hesitancy_df[, -1]),
  sd = apply(state_hesitancy_df[, -1], 1, sd),
  x97.5 = apply(state_hesitancy_df[, -1], 1, quantile, 0.975),
  x2.5 = apply(state_hesitancy_df[, -1], 1, quantile, 0.025)
)

saveRDS(hes_woBias_by_states, "output/hes_woBias_by_states.rds")
