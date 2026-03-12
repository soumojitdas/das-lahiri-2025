# =============================================================================
# 05_fit_models.R
# Fit the four competing models (M1-M4) and M3_regional using Stan
# Requires: output/stan_data.rds
# Creates: output/stanfit_M1.rds ... output/stanfit_M4.rds,
#          output/stanfit_M3_rr.rds
# Paper reference: Tables 4.3-4.4 (model comparison), Table 4.6 (M3 posteriors)
# =============================================================================

library(rstan)
library(loo)

source("R/00_config.R")
stan_data <- readRDS("output/stan_data.rds")

# --- M1: Full model (est_C1, est_C2, Z1, Z2, wts, rep) ---
cat("Fitting M1 (full model)...\n")
stanfit_M1 <- stan(
  file = "stan/M1_full.stan",
  data = stan_data,
  cores = STAN_CORES, chains = STAN_CHAINS,
  iter = STAN_ITER, warmup = STAN_WARMUP,
  seed = STAN_SEED
)
saveRDS(stanfit_M1, "output/stanfit_M1.rds")

# --- M2: Drop est_C2 (est_C1, Z1, wts, rep) ---
cat("Fitting M2...\n")
stanfit_M2 <- stan(
  file = "stan/M2_no_C2.stan",
  data = stan_data,
  cores = STAN_CORES, chains = STAN_CHAINS,
  iter = STAN_ITER, warmup = STAN_WARMUP,
  seed = STAN_SEED
)
saveRDS(stanfit_M2, "output/stanfit_M2.rds")

# --- M3: Selected model (est_C1, wts, rep) with v[S] + u[JS] random effects ---
# This is the paper's chosen model. Uses stronger sampling settings
# due to the larger parameter space (408 u[JS] random effects).
cat("Fitting M3 (selected model with u[JS])...\n")
stanfit_M3 <- stan(
  file = "stan/M3_selected.stan",
  data = stan_data,
  cores = M3_CORES, chains = M3_CHAINS,
  iter = M3_ITER, warmup = M3_WARMUP,
  control = list(adapt_delta = M3_ADAPT_DELTA, max_treedepth = M3_MAX_TREEDEPTH),
  seed = STAN_SEED
)
saveRDS(stanfit_M3, "output/stanfit_M3.rds")

# Print M3 posterior summary (Table 4.6)
M3_summary <- summary(stanfit_M3,
                       pars = c("a", "b", "c", "sigma_v", "sigma_u"),
                       probs = c(0.025, 0.1, 0.15, 0.85, 0.9, 0.975))
cat("\nM3 Posterior Summary (Table 4.6):\n")
print(M3_summary$summary)

# --- M4: Simplest model (est_C1, rep) ---
cat("Fitting M4...\n")
stanfit_M4 <- stan(
  file = "stan/M4_simplest.stan",
  data = stan_data,
  cores = STAN_CORES, chains = STAN_CHAINS,
  iter = STAN_ITER, warmup = STAN_WARMUP,
  seed = STAN_SEED
)
saveRDS(stanfit_M4, "output/stanfit_M4.rds")

# --- M3 with regional covariate ---
cat("Fitting M3 + regional...\n")
stanfit_M3_rr <- stan(
  file = "stan/M3_regional.stan",
  data = stan_data,
  cores = STAN_CORES, chains = STAN_CHAINS,
  iter = STAN_ITER, warmup = STAN_WARMUP,
  seed = STAN_SEED
)
saveRDS(stanfit_M3_rr, "output/stanfit_M3_rr.rds")
