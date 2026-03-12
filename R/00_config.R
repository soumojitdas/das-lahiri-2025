# =============================================================================
# 00_config.R
# MCMC configuration for Stan and brms models
# Source this before scripts 05, 08, or 12
# For smoke testing: set MCMC_TEST_MODE <- TRUE before sourcing
# =============================================================================

if (!exists("MCMC_TEST_MODE")) MCMC_TEST_MODE <- FALSE

if (MCMC_TEST_MODE) {
  cat("*** TEST MODE: reduced MCMC settings (iter=200, warmup=100, chains=2) ***\n")
  STAN_CHAINS  <- 2
  STAN_ITER    <- 200
  STAN_WARMUP  <- 100
  STAN_CORES   <- 2
  STAN_ADAPT_DELTA    <- 0.8
  STAN_MAX_TREEDEPTH  <- 10
  STAN_SEED    <- 17
  # M3 uses same test settings (no special treatment)
  M3_CHAINS  <- STAN_CHAINS
  M3_ITER    <- STAN_ITER
  M3_WARMUP  <- STAN_WARMUP
  M3_CORES   <- STAN_CORES
  M3_ADAPT_DELTA    <- STAN_ADAPT_DELTA
  M3_MAX_TREEDEPTH  <- STAN_MAX_TREEDEPTH
  # Bias model
  BIAS_CHAINS  <- STAN_CHAINS
  BIAS_ITER    <- STAN_ITER
  BIAS_WARMUP  <- STAN_WARMUP
  BIAS_CORES   <- STAN_CORES
  BIAS_ADAPT_DELTA    <- STAN_ADAPT_DELTA
  BIAS_MAX_TREEDEPTH  <- STAN_MAX_TREEDEPTH
  # brms (ICC)
  BRMS_CHAINS  <- STAN_CHAINS
  BRMS_ITER    <- STAN_ITER
  BRMS_WARMUP  <- STAN_WARMUP
  BRMS_CORES   <- STAN_CORES
  BRMS_ADAPT_DELTA <- STAN_ADAPT_DELTA
} else {
  # Production settings
  STAN_CHAINS  <- 2
  STAN_ITER    <- 2000
  STAN_WARMUP  <- 1000
  STAN_CORES   <- 2
  STAN_ADAPT_DELTA    <- 0.95
  STAN_MAX_TREEDEPTH  <- 12
  STAN_SEED    <- 17
  # M3: stronger sampling (408 u[JS] random effects)
  M3_CHAINS  <- 4
  M3_ITER    <- 3000
  M3_WARMUP  <- 1500
  M3_CORES   <- 4
  M3_ADAPT_DELTA    <- 0.97
  M3_MAX_TREEDEPTH  <- 17
  # Bias correction model
  BIAS_CHAINS  <- 5
  BIAS_ITER    <- 3000
  BIAS_WARMUP  <- 2000
  BIAS_CORES   <- 5
  BIAS_ADAPT_DELTA    <- 0.95
  BIAS_MAX_TREEDEPTH  <- 12
  # brms (ICC)
  BRMS_CHAINS  <- 4
  BRMS_ITER    <- 2000
  BRMS_WARMUP  <- 1000
  BRMS_CORES   <- 4
  BRMS_ADAPT_DELTA <- 0.95
}
