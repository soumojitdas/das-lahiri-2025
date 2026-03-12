# =============================================================================
# 02_prep_weights.R
# Create group-level survey weights from individual-level UAS data
# Creates: data/group_pops_weights.csv
# Requires: 04_prep_stan_data.R must have been run (needs uas_wave16 loaded)
#           OR load data directly
# =============================================================================

library(readr)
library(tidyverse)

uas_wave16 <- read_csv("data/uas_wave16.csv")
group_pops <- read_csv("data/group_pops.csv")

# Aggregate individual weights into comma-separated strings per demographic cell
weights_uas <- uas_wave16 %>%
  group_by(State, race, hisplatino, age_cat) %>%
  summarise(weights_string = paste(final_weight, collapse = ","),
            n = n(),
            .groups = "drop")

# Merge with population counts (left join keeps unrepresented cells)
group_pops_weights <- merge(group_pops, weights_uas, all.x = TRUE)
group_pops_weights <- group_pops_weights %>%
  replace_na(list(weights_string = "0", n = 0)) %>%
  rename(rhga = bcdh)

write.csv(group_pops_weights, "data/group_pops_weights.csv", row.names = FALSE)
