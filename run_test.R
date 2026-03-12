# =============================================================================
# run_test.R
# Smoke test: run the Table 4.7 pipeline with reduced MCMC settings
# Usage: Rscript run_test.R
# =============================================================================

cat("=== Pipeline smoke test (iter=200, warmup=100, chains=2) ===\n\n")
t0 <- Sys.time()

MCMC_TEST_MODE <- TRUE

# --- Data preparation ---
if (file.exists("data/sc-est2019-alldata5.csv")) {
  cat("--- 01_prep_census.R ---\n")
  source("R/01_prep_census.R")
} else {
  cat("--- 01_prep_census.R --- SKIPPED (external census file not available; using pre-built outputs)\n")
}

cat("\n--- 02_prep_weights.R ---\n")
source("R/02_prep_weights.R")

cat("\n--- 03_prep_representation.R ---\n")
source("R/03_prep_representation.R")

cat("\n--- 04_prep_stan_data.R ---\n")
source("R/04_prep_stan_data.R")

# --- Bias correction model (the key computation) ---
cat("\n--- 08_fit_bias_model.R ---\n")
source("R/08_fit_bias_model.R")

# --- Direct estimates ---
cat("\n--- 07_direct_estimates.R ---\n")
source("R/07_direct_estimates.R")

# --- HB estimates ---
cat("\n--- 09_estimate_hesitancy.R ---\n")
source("R/09_estimate_hesitancy.R")

cat("\n--- 10_estimate_hesitancy_bias.R ---\n")
source("R/10_estimate_hesitancy_bias.R")

# --- Final table and plots ---
cat("\n--- 11_final_estimates.R ---\n")
source("R/11_final_estimates.R")

cat("\n=== Pipeline test complete ===\n")
cat("Total time:", round(difftime(Sys.time(), t0, units = "mins"), 1), "minutes\n")
cat("Output files:\n")
print(list.files("output/"))
