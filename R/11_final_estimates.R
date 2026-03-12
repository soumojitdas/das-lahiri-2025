# =============================================================================
# 11_final_estimates.R
# Combine HB model estimates with direct survey estimates for comparison
# Produces confidence ribbon plots (Figures 4.2-4.3) and SE ratio plot (Fig 4.4)
# Requires: output/hes_woBias_by_states.rds, output/direct_estimates.rds,
#           and optionally output/hes_withBias_by_states.rds
# Paper reference: Table 4.7, Figures 4.2-4.4
# =============================================================================

library(tidyverse)
library(ggplot2)

# Load estimates
hes_woBias_by_states <- readRDS("output/hes_woBias_by_states.rds")
direct_estimates <- readRDS("output/direct_estimates.rds")

# If bias-corrected estimates exist, load them too
if (file.exists("output/hes_withBias_by_states.rds")) {
  hes_withBias_by_states <- readRDS("output/hes_withBias_by_states.rds")
}

# Load sample sizes for ordering (only need State and samps)
uas_samps <- read.csv("data/uas_samps.csv") %>% select(State, samps)

# --- Merge HB estimates with direct estimates and sample sizes ---

hes_woBias_by_states <- merge(hes_woBias_by_states, uas_samps)
hes_woBias_by_states <- left_join(
  hes_woBias_by_states,
  direct_estimates %>% select(State, uas_est, ci_l, ci_u)
)

# --- Figure 4.2: Confidence ribbon plot (w/o bias correction) ---

hes_woBias_by_states <- hes_woBias_by_states %>%
  mutate(State = reorder(State, samps)) %>%
  mutate(State_numeric = as.numeric(factor(State)))

p_ribbons <- ggplot(hes_woBias_by_states) +
  # HB model confidence ribbon
  geom_ribbon(aes(x = State_numeric, ymin = x2.5, ymax = x97.5, fill = "HB Model"),
              alpha = 0.6) +
  # Direct survey confidence ribbon
  geom_ribbon(aes(x = State_numeric, ymin = ci_l, ymax = ci_u, fill = "Survey"),
              alpha = 0.6) +
  # HB model line and points
  geom_line(aes(x = State_numeric, y = estimate, color = "HB Model"), size = 1.1) +
  geom_point(aes(x = State_numeric, y = estimate, color = "HB Model"), size = 4) +
  # Direct survey line and points
  geom_line(aes(x = State_numeric, y = uas_est, color = "Survey"), size = 1.1) +
  geom_point(aes(x = State_numeric, y = uas_est, color = "Survey"), size = 4) +
  theme_bw() +
  theme(axis.text.x = element_text(angle = 41, hjust = 1, size = 14),
        axis.text.y = element_text(size = 14),
        axis.title = element_text(size = 16),
        legend.text = element_text(size = 14),
        legend.title = element_text(size = 16)) +
  scale_fill_manual(name = "Estimate Type",
                    values = c("HB Model" = "#FBB4AE", "Survey" = "#B2DF8A")) +
  scale_color_manual(name = "Estimate Type",
                     values = c("HB Model" = "#DE2D26", "Survey" = "#33A02C")) +
  labs(title = "HB Model vs Survey Estimates with Confidence Ribbons",
       y = "Estimates",
       x = "States in increasing order of sample sizes") +
  scale_x_continuous(breaks = hes_woBias_by_states$State_numeric,
                     labels = hes_woBias_by_states$State)

ggsave("output/woBias_CI-ribbons.pdf", p_ribbons, width = 16, height = 8)

# --- Figure 4.3: With bias correction (if available) ---

if (exists("hes_withBias_by_states")) {
  hes_withBias_by_states <- merge(hes_withBias_by_states, uas_samps)
  hes_withBias_by_states <- left_join(
    hes_withBias_by_states,
    direct_estimates %>% select(State, uas_est, ci_l, ci_u)
  )

  hes_withBias_by_states <- hes_withBias_by_states %>%
    mutate(State = reorder(State, samps)) %>%
    mutate(State_numeric = as.numeric(factor(State)))

  p_bias <- ggplot(hes_withBias_by_states) +
    # HB model confidence ribbon
    geom_ribbon(aes(x = State_numeric, ymin = x2.5, ymax = x97.5, fill = "HB Model"),
                alpha = 0.6) +
    # Direct survey confidence ribbon
    geom_ribbon(aes(x = State_numeric, ymin = ci_l, ymax = ci_u, fill = "Survey"),
                alpha = 0.6) +
    # HB model line and points
    geom_line(aes(x = State_numeric, y = estimate, color = "HB Model"), size = 1.1) +
    geom_point(aes(x = State_numeric, y = estimate, color = "HB Model"), size = 4) +
    # Direct survey line and points
    geom_line(aes(x = State_numeric, y = uas_est, color = "Survey"), size = 1.1) +
    geom_point(aes(x = State_numeric, y = uas_est, color = "Survey"), size = 4) +
    theme_bw() +
    theme(axis.text.x = element_text(angle = 41, hjust = 1, size = 14),
          axis.text.y = element_text(size = 14),
          axis.title = element_text(size = 16),
          legend.text = element_text(size = 14),
          legend.title = element_text(size = 16)) +
    scale_fill_manual(name = "Estimate Type",
                      values = c("HB Model" = "#FBB4AE", "Survey" = "#B2DF8A")) +
    scale_color_manual(name = "Estimate Type",
                       values = c("HB Model" = "#DE2D26", "Survey" = "#33A02C")) +
    labs(title = "HB Model vs Survey Estimates with Confidence Ribbons (Bias Corrected)",
         y = "Estimates",
         x = "States in increasing order of sample sizes") +
    scale_x_continuous(breaks = hes_withBias_by_states$State_numeric,
                       labels = hes_withBias_by_states$State)

  ggsave("output/wBias_CI-ribbons.pdf", p_bias, width = 16, height = 8)
}

# --- Figure 4.4: SE ratio plot ---
se_ratio_df <- data.frame(
  State = hes_woBias_by_states$State,
  samps = hes_woBias_by_states$samps,
  se_ratio = direct_estimates$se / hes_woBias_by_states$sd
)

p_se <- se_ratio_df %>%
  ggplot(aes(x = reorder(State, samps))) +
  geom_point(aes(y = se_ratio), size = 3) +
  geom_hline(yintercept = 1, linetype = "dashed") +
  xlab("States in increasing order of sample sizes") +
  ylab("direct_se / HB_se") +
  theme_bw() +
  theme(axis.text.x = element_text(size = 11, angle = 55, hjust = 1))

ggsave("output/se_ratios.pdf", p_se, width = 12, height = 6)

# --- Table 4.7 summary ---
cat("\nState-level estimates summary (first 10 rows):\n")
print(head(hes_woBias_by_states %>%
             select(State, estimate, sd, x2.5, x97.5, uas_est, samps), 10))
