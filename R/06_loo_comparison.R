# =============================================================================
# 06_loo_comparison.R
# Leave-One-Out Cross-Validation (LOO-CV) model comparison
# Compares M1-M4, weight sensitivity variants (log, inv, no-FB)
# Requires: output/stanfit_M1.rds ... output/stanfit_M4.rds, output/stan_data.rds
# Creates: LOO comparison tables (Tables 4.3-4.5)
# Paper reference: Tables 4.3, 4.4, 4.5
# =============================================================================

library(rstan)
library(loo)
library(stargazer)

stan_data <- readRDS("output/stan_data.rds")

# --- Load fitted models (M1-M4) ---
stanfit_M1 <- readRDS("output/stanfit_M1.rds")
stanfit_M2 <- readRDS("output/stanfit_M2.rds")
stanfit_M3 <- readRDS("output/stanfit_M3.rds")
stanfit_M4 <- readRDS("output/stanfit_M4.rds")

# --- Compute LOO for M1-M4 ---
compute_loo <- function(stanfit, label) {
  cat(paste0("Computing LOO for ", label, "...\n"))
  log_lik <- extract_log_lik(stanfit, merge_chains = FALSE)
  r_eff <- relative_eff(exp(log_lik), cores = 4)
  loo(log_lik, r_eff = r_eff, cores = 4)
}

loo_M1 <- compute_loo(stanfit_M1, "M1")
loo_M2 <- compute_loo(stanfit_M2, "M2")
loo_M3 <- compute_loo(stanfit_M3, "M3")
loo_M4 <- compute_loo(stanfit_M4, "M4")

# Table 4.3-4.4: Main model comparison
cat("\n=== Table 4.3-4.4: LOO Comparison of M1-M4 ===\n")
main_comparison <- loo_compare(loo_M1, loo_M2, loo_M3, loo_M4)
print(main_comparison, digits = 3)

stargazer(data.frame(main_comparison)[, 1:2], summary = FALSE, digits = 3)

# --- Weight sensitivity analysis (Table 4.5) ---
# Fit log-weight, inverse-weight, and no-FB variants

cat("\nFitting weight sensitivity models...\n")

stanfit_M3_log <- stan(
  file = "stan/M3_log_weights.stan",
  data = stan_data,
  cores = 2, chains = 2,
  seed = 17
)

stanfit_M3_inv <- stan(
  file = "stan/M3_inv_weights.stan",
  data = stan_data,
  cores = 2, chains = 2,
  seed = 17
)

stanfit_M3_noFB <- stan(
  file = "stan/M3_no_FB.stan",
  data = stan_data,
  cores = 2, chains = 2,
  seed = 17
)

loo_M3_log <- compute_loo(stanfit_M3_log, "M3_log")
loo_M3_inv <- compute_loo(stanfit_M3_inv, "M3_inv")
loo_M3_noFB <- compute_loo(stanfit_M3_noFB, "M3_noFB")

# Table 4.5: Weight transformation comparison
cat("\n=== Table 4.5: Weight Sensitivity (M3 vs log vs inv) ===\n")
wt_comparison <- loo_compare(loo_M3, loo_M3_log, loo_M3_inv)
print(wt_comparison, digits = 3)

stargazer(data.frame(wt_comparison)[, 1:2], summary = FALSE, digits = 3)

# M3 vs no-FB
cat("\n=== M3 vs M3 without FB covariate ===\n")
fb_comparison <- loo_compare(loo_M3, loo_M3_noFB)
print(fb_comparison, digits = 3)

stargazer(data.frame(fb_comparison)[, 1:2], summary = FALSE, digits = 3)
