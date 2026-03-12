# =============================================================================
# 03_prep_representation.R
# Build representation adjustment dataframes (a_i1, a_i2, a_i3 weights)
# Creates: data/representation_df.csv, data/represented_df.csv,
#          data/represented_in_others_df.csv
# Paper reference: Section 2.3, Table 4.2
# =============================================================================

library(readr)
library(tidyverse)

uas_wave16 <- read.csv("data/uas_wave16.csv")
group_pops_weights <- read.csv("data/group_pops_weights.csv")

# Step 1: Group data and create 'rhga' identifier
groups_df <- uas_wave16 %>%
  group_by(State, race, hisplatino, gender, age_cat) %>%
  summarise(n = n(), .groups = "drop") %>%
  mutate(rhga = paste(race, hisplatino, gender, age_cat, sep = "_"))

# group_pops_weights already has 'rhga' column

# Step 2: List of all demographic groups across all states
total_state_groups <- group_pops_weights %>%
  summarise(groups_string = paste(unique(rhga), collapse = ","),
            .groups = "drop")

all_groups_string <- total_state_groups$groups_string

# Step 3: Determine represented and unrepresented groups per state
states_groups <- groups_df %>%
  group_by(State) %>%
  summarise(
    represented_groups = paste(unique(rhga), collapse = ","),
    n_represented = n_distinct(rhga),
    .groups = "drop"
  ) %>%
  rowwise() %>%
  mutate(
    unrepresented = paste(setdiff(
      unlist(strsplit(all_groups_string, ",")),
      unlist(strsplit(represented_groups, ","))
    ), collapse = ","),
    n_unrepresented = length(unlist(strsplit(unrepresented, ",")))
  )

# Step 4: Determine which unrepresented groups appear in other states
states_groups <- states_groups %>%
  rowwise() %>%
  mutate(
    represented_in_other_states = paste(intersect(
      unlist(strsplit(unrepresented, ",")),
      unique(unlist(strsplit(
        paste(states_groups$represented_groups[-which(states_groups$State == State)], collapse = ","),
        ","
      )))
    ), collapse = ","),
    n_represented_in_other_states = length(unlist(strsplit(represented_in_other_states, ",")))
  )

# Step 5: Build long-form dataframes
represented_df <- states_groups %>%
  select(State, represented_groups) %>%
  separate_rows(represented_groups, sep = ",") %>%
  rename(rhga = represented_groups)

represented_in_others_df <- states_groups %>%
  select(State, represented_in_other_states) %>%
  separate_rows(represented_in_other_states, sep = ",") %>%
  rename(rhga = represented_in_other_states)

# Step 6: Merge with group population weights
represented_df <- represented_df %>%
  left_join(group_pops_weights, by = c("State", "rhga"))

represented_in_others_df <- represented_in_others_df %>%
  left_join(group_pops_weights, by = c("State", "rhga"))

# Step 7: Calculate a_i1, a_i2, a_i3
# b_rep = group_pop / state_pop for represented groups
represented_df <- represented_df %>%
  mutate(b_rep = group_pop / state_pop)

# b_repinothers = group_pop / state_pop for groups represented in other states
represented_in_others_df <- represented_in_others_df %>%
  mutate(b_repinothers = group_pop / state_pop)

# a_i1 = sum of b_rep per state, a_i2 = sum of b_repinothers per state
representation_df <- represented_df %>%
  group_by(State) %>%
  summarise(a_i1 = sum(group_pop) / mean(state_pop), .groups = "drop")

rep_in_others_summary <- represented_in_others_df %>%
  group_by(State) %>%
  summarise(a_i2 = sum(group_pop) / mean(state_pop), .groups = "drop")

representation_df <- representation_df %>%
  left_join(rep_in_others_summary, by = "State") %>%
  mutate(a_i3 = 1 - a_i1 - a_i2)

# Write outputs
write.csv(representation_df, "data/representation_df.csv", row.names = FALSE)
write.csv(represented_df, "data/represented_df.csv", row.names = FALSE)
write.csv(represented_in_others_df, "data/represented_in_others_df.csv", row.names = FALSE)

# Verification: a_i3 should be approximately 0 (Table 4.2)
cat("Summary of a_i3 (should be near 0):\n")
print(summary(representation_df$a_i3))
