# Approximate Hierarchical Bayes Small Area Estimation with Poststratification

Replication code for:

> Das, S. and Lahiri, P. (2025). "Approximate hierarchical Bayes small area estimation using Natural Exponential Family with Quadratic Variance Function and poststratification." *Survey Methodology*, **51**(2). [[PDF]](https://publications.gc.ca/collections/collection_2025/statcan/12-001-x/12-001-x2025002-11-eng.pdf)

## Overview

This project estimates COVID-19 vaccine hesitancy across 51 US areas (50 states + DC) using a Bayesian hierarchical model that combines:

- **Understanding America Study (UAS)** probability survey data (Wave 16, Oct-Nov 2020)
- **Facebook COVID-19 Symptom Survey** (comorbidity estimates)
- **Census Bureau Population Estimates Program** (poststratification populations)
- **COVID Tracking Project** (testing/positivity rates)

The methodology incorporates survey weights to address informative sampling and uses a poststratification approach for small area estimation with bias correction.

## Requirements

- **R** >= 4.0
- **Stan** (via `rstan` >= 2.26)
- R packages: `rstan`, `loo`, `brms`, `tidyverse`, `survey`, `future.apply`, `progressr`, `stargazer`

```r
install.packages(c("rstan", "loo", "brms", "tidyverse", "survey",
                    "future.apply", "progressr", "stargazer"))
```

## Quick Start: Reproducing Table 4.7

Table 4.7 is the paper's main result — state-level vaccine hesitancy estimates comparing direct survey estimates, HB estimates without bias correction, and HB estimates with bias correction.

**Critical path (6 scripts):**

```
Step 1:  01 → 02 → 03 → 04       Data preparation
Step 2:  08_fit_bias_model.R      Fit bias correction model
Step 3:  07_direct_estimates.R    Direct survey estimates
         09_estimate_hesitancy.R  HB estimates w/o bias correction
         10_estimate_hesitancy_bias.R  HB estimates w/ bias correction
Step 4:  11_final_estimates.R     Assemble Table 4.7 + plots
```

Steps 07, 09, and 10 can run after Step 2 completes. Step 3 scripts (07, 09, 10) are independent of each other. Step 4 requires all of Step 3.

**Key:** `bias_correction.stan` (fit in Step 2) jointly estimates a "true" (survey-weighted) and "biased" (unweighted) sub-model in a single MCMC run. This produces `theta_true` (used by scripts 09 and 10) and `bias` (used by script 10). The standalone M3 fit (script 05) is only needed for Table 4.6 and model comparison — it is *not* required for Table 4.7.

### Smoke Test

To verify the pipeline runs end-to-end with reduced MCMC settings (iter=200, warmup=100, chains=2):

```r
Rscript run_test.R
```

This runs scripts 01-04, 07-11 with test settings. Results will not be numerically meaningful but confirm all code executes without error.

## Full Pipeline

| Script | Description | Paper Reference |
|--------|-------------|-----------------|
| `01_prep_census.R` | Census population data prep | - |
| `02_prep_weights.R` | Survey weight aggregation | - |
| `03_prep_representation.R` | Representation adjustment (a_i1, a_i2, a_i3) | Table 4.2 |
| `04_prep_stan_data.R` | Build Stan data list | - |
| `05_fit_models.R` | Fit M1-M4 + M3_regional | Tables 4.3-4.6 |
| `06_loo_comparison.R` | LOO-CV model comparison | Tables 4.3-4.5 |
| `07_direct_estimates.R` | Direct survey estimates | Table 4.7 |
| `08_fit_bias_model.R` | Fit bias correction model | Section 2.4 |
| `09_estimate_hesitancy.R` | State estimates w/o bias correction | Table 4.7 |
| `10_estimate_hesitancy_bias.R` | State estimates w/ bias correction | Table 4.7, Fig 4.3 |
| `11_final_estimates.R` | Comparison plots and tables | Figs 4.2-4.4, Table 4.7 |
| `12_icc_analysis.R` | ICC for survey weights | Section 4.3, Fig 4.1 |

**Dependencies:** Scripts 05-06 (model selection) and 12 (ICC) are independent supplementary analyses. For Table 4.7, only 01-04, 07-11 are needed. Scripts 08-10 are sequential; 07 can run in parallel with 08.

## Directory Structure

```
R/              00_config.R (MCMC settings) + 12 numbered scripts (01-12)
stan/           9 Stan model files
data/           Survey and population data (CSVs)
output/         Generated at runtime (plots, fitted models, estimates)
run_test.R      Smoke test (reduced MCMC, runs Table 4.7 pipeline)
```

## Stan Models

| File | Paper Label | Covariates |
|------|-------------|------------|
| `M1_full.stan` | M1 | est_C1, est_C2, Z1, Z2, wts, rep |
| `M2_no_C2.stan` | M2 | est_C1, Z1, wts, rep |
| `M3_selected.stan` | **M3 (selected)** | est_C1, wts, rep; v[S] + u[JS] random effects |
| `M4_simplest.stan` | M4 | est_C1, rep |
| `M3_regional.stan` | M3 + regional | est_C1, wts, rep, rr |
| `M3_log_weights.stan` | Sensitivity | log(wts), est_C1, rep |
| `M3_inv_weights.stan` | Sensitivity | 1/wts, est_C1, rep |
| `M3_no_FB.stan` | Sensitivity | est_C1, rep (no wts) |
| `bias_correction.stan` | Bias correction | Dual model (Section 2.4) |

## Data

All data files are in `data/`. The primary survey data (`uas_wave16.csv`) contains 6,081 respondents.

Key variables in `uas_wave16.csv`:
- `cr030_binary`: Vaccine hesitancy (1 = not "very likely" to vaccinate)
- `final_weight`: Survey weight
- `State`, `race`, `hisplatino`, `gender`, `age_cat`: Demographics
- `est_C1`: Facebook comorbidity estimate (proportion)
- `rep_percent`: Percentage of Republican votes (2020 presidential election)

### External Data

`sc-est2019-alldata5.csv` (Census PEP) is required only for regenerating `01_prep_census.R` outputs. Download from the [Census Bureau](https://www.census.gov/programs-surveys/popest.html). Pre-built outputs are included in `data/`.

## Reproducibility

- Random seed: `17` (used throughout)
- Stan (M1, M2, M4, M3_regional): 2 chains, 2000 iterations (1000 warmup)
- Stan (M3, selected model): 4 chains, 3000 iterations (1500 warmup), `adapt_delta = 0.97`, `max_treedepth = 17`
- Bias correction model: 5 chains, 3000 iterations (2000 warmup), `adapt_delta = 0.95`

## Citation

```bibtex
@article{das2025approximate,
  title={Approximate hierarchical Bayes small area estimation using Natural Exponential Family with Quadratic Variance Function and poststratification},
  author={Das, Soumojit and Lahiri, Partha},
  journal={SURVEY METHODOLOGY},
  volume={51},
  number={2},
  year={2025},
  publisher={STATISTICS CANADA 100 TUNNEYS PASTURE DRIVEWAY, OTTAWA, ONTARIO K1A 0T6, CANADA}
}
```

## Acknowledgments

The research was partially supported by the U.S. National Science Foundation Grant SES-1758808 awarded to the second author. The project relies on data from survey(s) administered by the [Understanding America Study (UAS)](https://uasdata.usc.edu/), maintained by the Center for Economic and Social Research (CESR) at the University of Southern California (USC). The content of this paper is solely the responsibility of the authors and does not necessarily represent the official views of USC or UAS. The collection of the UAS COVID-19 tracking data is supported in part by the Bill & Melinda Gates Foundation and by grant U01AG054580 from the National Institute on Aging. This research uses survey data from Carnegie Mellon University's Delphi Group through data sharing. Please visit https://cmu-delphi.github.io/delphi-epidata/symptom-survey/ for further information on the survey.
