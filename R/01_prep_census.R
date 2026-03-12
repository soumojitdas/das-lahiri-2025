# =============================================================================
# 01_prep_census.R
# Prepare Census Bureau Population Estimates Program (PEP) data
# Creates: group_pops.csv, state_pops.csv, PeP_age_df.csv
#
# NOTE: This script requires sc-est2019-alldata5.csv from the Census Bureau.
#       The output CSVs are already provided in data/ so this script only needs
#       to be re-run if regenerating from the raw Census source.
# =============================================================================

library(readr)
library(tidyverse)

sc_est2019_alldata5 <- read_csv("sc-est2019-alldata5.csv")

# Filter to adults (18+), non-total sex, non-total origin
sc_est2019_alldata5 <- subset(sc_est2019_alldata5, AGE > 17 & SEX > 0 & ORIGIN > 0)

# Create demographic categories
sc_est2019_alldata5 <- sc_est2019_alldata5 %>% mutate(
  age_cat = case_when(
    18 <= AGE & AGE <= 24 ~ 1,
    25 <= AGE & AGE <= 34 ~ 2,
    35 <= AGE & AGE <= 44 ~ 3,
    45 <= AGE & AGE <= 54 ~ 4,
    55 <= AGE & AGE <= 64 ~ 5,
    65 <= AGE & AGE <= 74 ~ 6,
    AGE >= 75 ~ 7),
  gender = ifelse(SEX == 1, "Male", "Female"),
  hisplatino = ifelse(ORIGIN == 1, "No", "Yes"),
  race = ifelse(RACE == 1, "White", ifelse(RACE == 2, "Black", ifelse(RACE == 4, "Asian", "Others")))
)

sc_est2019_alldata5 <- sc_est2019_alldata5 %>%
  mutate(bcdh = paste(race, hisplatino, gender, age_cat, sep = "_"))

# Group populations by demographic cell and state
group_pops <- sc_est2019_alldata5 %>%
  group_by(bcdh, NAME) %>%
  summarise(group_pop = sum(POPESTIMATE2019), .groups = "drop")

state_pops <- sc_est2019_alldata5 %>%
  group_by(NAME) %>%
  summarise(state_pop = sum(POPESTIMATE2019), .groups = "drop")

group_pops <- merge(group_pops, state_pops)

colnames(group_pops)[1] <- "State"
colnames(state_pops)[1] <- "State"

# Age dataframe: mean age by state-gender-race-hispanic group
age_df <- sc_est2019_alldata5 %>%
  group_by(NAME, gender, race, hisplatino) %>%
  summarise(mean_age_groupwise = sum(POPESTIMATE2019 * AGE) / sum(POPESTIMATE2019),
            total_pop_groupwise = sum(POPESTIMATE2019),
            .groups = "drop")

names(age_df)[1] <- "State"
age_df <- merge(age_df, state_pops)

# Write outputs
write.csv(group_pops, "data/group_pops.csv", row.names = FALSE)
write.csv(state_pops, "data/state_pops.csv", row.names = FALSE)
write.csv(age_df, "data/PeP_age_df.csv", row.names = FALSE)
