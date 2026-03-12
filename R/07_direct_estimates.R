# =============================================================================
# 07_direct_estimates.R
# Compute direct design-based survey estimates of vaccine hesitancy by state
# Creates: output/direct_estimates.rds
# Paper reference: Table 4.7 (direct column), Figures 4.2-4.3 (green line)
# =============================================================================

library(survey)
library(tidyverse)

uas_wave16 <- read.csv("data/uas_wave16.csv")

# Hesitancy = 1 - cr030_binary (where cr030_binary = 1 means "very likely to vaccinate")
uas_wave16 <- uas_wave16 %>% mutate(cr030_binary_hes = 1 - cr030_binary)

design <- svydesign(ids = ~1, data = uas_wave16, weights = ~final_weight)

direct_estimates <- svyby(
  ~ cr030_binary_hes,
  ~ State,
  svyciprop,
  design = design,
  method = "logit",
  vartype = c("se", "ci")
)

direct_estimates <- direct_estimates %>% rename(uas_est = cr030_binary_hes)

# Clean up the auto-generated SE column name
se_col <- grep("^se", names(direct_estimates), value = TRUE)
if (length(se_col) == 1) names(direct_estimates)[names(direct_estimates) == se_col] <- "se"

saveRDS(direct_estimates, "output/direct_estimates.rds")
