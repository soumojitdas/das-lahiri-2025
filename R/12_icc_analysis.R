# =============================================================================
# 12_icc_analysis.R
# Intraclass Correlation (ICC) analysis for survey weights and vaccine hesitancy
# within poststratification cells, using Bayesian hierarchical models (brms)
# Requires: data/uas_wave16.csv
# Creates: output/ICC_w.pdf, output/vaccine_hesitancy_icc.pdf
# Paper reference: Section 4.3, Figure 4.1
# =============================================================================

library(brms)
library(tidyverse)
library(bayesplot)

source("R/00_config.R")
set.seed(17)

uas_wave16 <- read.csv("data/uas_wave16.csv")

# Hesitancy variable
uas_wave16 <- uas_wave16 %>%
  mutate(cr030_binary_hes = 1 - cr030_binary)

# Create poststratification cell identifier
uas_wave16 <- uas_wave16 %>%
  mutate(ps_cell = paste(State, race, hisplatino, age_cat, gender, sep = "_"),
         ps_cell_factor = as.factor(ps_cell))

# --- ANOVA of survey weights across poststratification cells ---
group_pops_weights <- read.csv("data/group_pops_weights.csv")

# Expand weights_string into individual rows
expanded_df <- group_pops_weights %>%
  filter(n > 0) %>%
  mutate(weights_list = strsplit(weights_string, ",")) %>%
  unnest(weights_list) %>%
  mutate(weights_numeric = as.numeric(weights_list),
         ps_cell = paste(State, race, hisplatino, age_cat, gender, sep = "_"))

anova_wts <- aov(weights_numeric ~ ps_cell, data = expanded_df)
cat("ANOVA of survey weights across ps cells:\n")
print(summary(anova_wts))

# --- Chi-square goodness-of-fit: sample vs population distribution ---
state_pops <- read.csv("data/state_pops.csv")
n_by_state <- uas_wave16 %>% group_by(State) %>% summarise(n = n(), .groups = "drop")
sample_sizes <- left_join(n_by_state, state_pops, by = "State")

chisq_test <- chisq.test(x = sample_sizes$n, p = sample_sizes$state_pop / sum(sample_sizes$state_pop))
cat("\nChi-square goodness-of-fit (sample vs population):\n")
print(chisq_test)

# --- ANOVA of response across ps cells ---
cat("\nANOVA of vaccine hesitancy across ps cells:\n")
print(summary(aov(cr030_binary ~ ps_cell, data = uas_wave16)))

# --- Model for vaccine hesitancy response variable ---
cat("Fitting model for response variable (vaccine hesitancy)...\n")
model_y <- brm(
  formula = cr030_binary_hes ~ 1 + (1 | ps_cell_factor),
  data = uas_wave16,
  family = bernoulli(),
  prior = c(
    prior(normal(0, 5), class = "Intercept"),
    prior(cauchy(0, 5), class = "sd", group = "ps_cell_factor")
  ),
  control = list(adapt_delta = BRMS_ADAPT_DELTA),
  chains = BRMS_CHAINS,
  cores = BRMS_CORES,
  iter = BRMS_ITER,
  warmup = BRMS_WARMUP,
  seed = 42
)

# --- Model for survey weights ---
cat("Fitting model for survey weights...\n")
model_w <- brm(
  formula = final_weight ~ 1 + (1 | ps_cell_factor),
  data = uas_wave16,
  family = gaussian(),
  prior = c(
    prior(normal(0, 5), class = "Intercept"),
    prior(cauchy(0, 5), class = "sd", group = "ps_cell_factor"),
    prior(cauchy(0, 5), class = "sigma")
  ),
  control = list(adapt_delta = BRMS_ADAPT_DELTA),
  chains = BRMS_CHAINS,
  cores = BRMS_CORES,
  iter = BRMS_ITER,
  warmup = BRMS_WARMUP,
  seed = 43
)

# --- Calculate ICC from posterior samples ---

# For binary response: use posterior predicted probabilities
posterior_probs <- posterior_epred(model_y)
n_draws <- nrow(posterior_probs)

bernoulli_var_samples <- numeric(n_draws)
for (i in 1:n_draws) {
  probs <- posterior_probs[i, ]
  bernoulli_var_samples[i] <- mean(probs * (1 - probs))
}

post_samples_y <- posterior_samples(model_y)
variance_intercept_y <- post_samples_y$sd_ps_cell_factor__Intercept^2
icc_y_samples <- variance_intercept_y / (variance_intercept_y + bernoulli_var_samples)

# For survey weights: standard variance decomposition
post_samples_w <- posterior_samples(model_w)
variance_intercept_w <- post_samples_w$sd_ps_cell_factor__Intercept^2
residual_var_w <- post_samples_w$sigma^2
icc_w_samples <- variance_intercept_w / (variance_intercept_w + residual_var_w)

# Summary statistics
summary_y <- c(
  mean = mean(icc_y_samples),
  median = median(icc_y_samples),
  sd = sd(icc_y_samples),
  q025 = quantile(icc_y_samples, 0.025),
  q975 = quantile(icc_y_samples, 0.975)
)

summary_w <- c(
  mean = mean(icc_w_samples),
  median = median(icc_w_samples),
  sd = sd(icc_w_samples),
  q025 = quantile(icc_w_samples, 0.025),
  q975 = quantile(icc_w_samples, 0.975)
)

cat("ICC for vaccine hesitancy:\n"); print(summary_y)
cat("ICC for survey weights:\n"); print(summary_w)

# P(rho > 0.75) for survey weights (reported in paper)
prob_w <- mean(icc_w_samples > 0.75)
cat(paste0("P(rho > 0.75) for survey weights: ", round(prob_w, 4), "\n"))

# --- Plots ---

icc_y_df <- data.frame(ICC = icc_y_samples, Type = "Vaccine Hesitancy")
icc_w_df <- data.frame(ICC = icc_w_samples, Type = "Survey Weights")

p_y <- ggplot(icc_y_df, aes(x = ICC)) +
  geom_density(fill = "dodgerblue", alpha = 0.7) +
  labs(title = "Posterior Distribution of ICC for Vaccine Hesitancy",
       x = "ICC", y = "Density") +
  theme_bw() +
  theme(plot.title = element_text(hjust = 0.5))

p_w <- ggplot(icc_w_df, aes(x = ICC)) +
  geom_density() +
  labs(title = "Posterior Distribution of ICC",
       x = "ICC", y = "Density") +
  theme_bw() +
  theme(plot.title = element_text(hjust = 0.5))

ggsave("output/vaccine_hesitancy_icc.pdf", p_y, width = 8, height = 5)
ggsave("output/ICC_w.pdf", p_w, width = 8, height = 5)
