# =============================================================================
# 08_fit_bias_model.R
# Fit the dual bias correction model
# Estimates both "true" (with weights) and "biased" (without weights) models
# simultaneously, producing bias = theta_true - theta_biased
# Requires: output/stan_data.rds
# Creates: output/stanfit_bias.rds
# Paper reference: Section 2.4
# =============================================================================

library(rstan)

source("R/00_config.R")
stan_data <- readRDS("output/stan_data.rds")

cat("Fitting bias correction model...\n")

stanfit_bias <- stan(
  file = "stan/bias_correction.stan",
  data = stan_data,
  cores = BIAS_CORES,
  chains = BIAS_CHAINS,
  iter = BIAS_ITER,
  warmup = BIAS_WARMUP,
  control = list(adapt_delta = BIAS_ADAPT_DELTA, max_treedepth = BIAS_MAX_TREEDEPTH),
  seed = STAN_SEED
)

# Print summary of key parameters
cat("\nBias model summary:\n")
print(summary(
  stanfit_bias,
  pars = c("a_true", "b_true", "c_true",
           "sigma_v_true", "sigma_v_biased",
           "sigma_u_true", "sigma_u_biased"),
  probs = c(0.1, 0.15, 0.85, 0.9)
)$summary)

saveRDS(stanfit_bias, "output/stanfit_bias.rds")
