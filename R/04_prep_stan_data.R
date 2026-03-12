# =============================================================================
# 04_prep_stan_data.R
# Load all data and construct the stan_data list for model fitting
# Creates: output/stan_data.rds
# Also prepares: bc_df, MRP_df (used by estimation scripts)
# =============================================================================

library(readr)
library(tidyverse)

# --- Load data ---
uas_wave16 <- read_csv("data/uas_wave16.csv")
group_pops <- read_csv("data/group_pops.csv")
state_pops <- read_csv("data/state_pops.csv")
uas_samps <- read_csv("data/uas_samps.csv")
age_df <- read_csv("data/PeP_age_df.csv")

# --- Merge age info (first 5 cols: State, gender, race, mean_age_groupwise, total_pop_groupwise) ---
uas_wave16 <- merge(uas_wave16, age_df[, 1:5])

# --- Create State_bc interaction variable ---
uas_wave16 <- uas_wave16 %>% mutate(State_bc = paste(State, bc, sep = "_"))

State_bc <- uas_wave16 %>% expand(State, bc)
State_bc <- State_bc %>%
  mutate(State_bc = paste(State, bc, sep = "_")) %>%
  mutate(State_bc_num = 1:n())

uas_wave16 <- merge(uas_wave16, State_bc[, c("State_bc", "State_bc_num")])

# --- Build stan_data list ---
stan_data <- list(
  N = nrow(uas_wave16),
  J = 8,
  S = 51,
  JS = nrow(State_bc),
  y = uas_wave16$cr030_binary,
  bc = uas_wave16$bc_num,
  State = uas_wave16$State_num,
  State_bc = uas_wave16$State_bc_num,
  gender = uas_wave16$gender_num,
  age = uas_wave16$age_cat,
  est_C1 = qlogis(uas_wave16$est_C1),
  est_C2 = qlogis(uas_wave16$est_C2),
  Z1 = uas_wave16$Z1_testing_rate,
  Z2 = uas_wave16$Z2_positivity_rate,
  wts = uas_wave16$final_weight,
  rep = uas_wave16$rep_percent,
  rr = uas_wave16$est_by_regions
)

# --- Create bc_df (demographic group lookup) ---
bc_df <- unique(uas_wave16[, c("bc", "bc_num")]) %>% arrange(bc_num)
bc_df <- bc_df %>%
  mutate(race = word(bc, 1, sep = "_"),
         hisplatino = word(bc, 2, sep = "_"))

# --- Prepare MRP_df for unrepresented group estimation ---
represented_in_others_df <- read.csv("data/represented_in_others_df.csv")

MRP_df <- left_join(represented_in_others_df,
                    unique(uas_wave16 %>% select(State, est_C1, rep_percent)),
                    by = "State")

MRP_df <- MRP_df %>%
  separate(rhga, into = c("bc_part1", "bc_part2", "gender", "age"), sep = "_") %>%
  unite("bc", bc_part1, bc_part2, sep = "_")

MRP_df <- MRP_df %>% mutate(State_bc = paste(State, bc, sep = "_"))

MRP_df <- MRP_df %>% mutate(
  bc = as.numeric(as.factor(bc)),
  State = as.numeric(as.factor(State)),
  State_bc = as.numeric(as.factor(State_bc)),
  gender = as.numeric(as.factor(gender)),
  age = as.numeric(as.factor(age)),
  est_C1 = qlogis(est_C1),
  rep = rep_percent
)

# --- Save outputs ---
saveRDS(stan_data, "output/stan_data.rds")
saveRDS(uas_wave16, "output/uas_wave16_prepped.rds")
saveRDS(bc_df, "output/bc_df.rds")
saveRDS(MRP_df, "output/MRP_df.rds")
saveRDS(group_pops, "output/group_pops.rds")
saveRDS(state_pops, "output/state_pops.rds")
saveRDS(uas_samps, "output/uas_samps.rds")
