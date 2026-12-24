# Daily Function and Survival in Older Americans

Do older adults who struggle with everyday tasks die sooner, and does chronic disease explain it?

This R project follows **11,171 US adults aged 65+** from the NHANES survey (2003-2018) into national death records through 2019. The results are weighted to represent about 40 million people.

## Main result

![Survival by level of limitation](figures/survival.png)

| Most severe limitation | People | Share of US adults 65+ | Died within 5 years (95% CI) | Adjusted hazard ratio (95% CI) |
|---|---|---|---|---|
| None | 5,143 | 50% | 8% (8 to 9) | 1 (reference) |
| Mobility only: walking, stairs, needs equipment | 1,633 | 14% | 22% (19 to 24) | 1.65 (1.47 to 1.84) |
| Household tasks: money, chores, meals | 1,232 | 11% | 22% (19 to 25) | 1.72 (1.52 to 1.95) |
| Self-care: dressing, eating, getting out of bed | 3,163 | 24% | 34% (31 to 37) | 2.21 (2.00 to 2.45) |

The hazard ratios are adjusted for age, sex, race, education, income, smoking, survey cycle and seven chronic conditions.

- Trouble with self-care goes with about twice the death rate, even at the same age and with the same diagnoses.
- Chronic conditions explain only part of the link: for self-care, the hazard ratio falls from 2.74 to 2.21.
- The link is stronger early on: 3.1 in the first 5 years and 1.7 after that. A single hazard ratio is an average of the two.

![Hazard ratios](figures/hazard_ratios.png)

## A trap in this dataset

NHANES does not ask people who need special equipment to walk about walking a quarter mile or climbing stairs. Their answers are blank. If blanks are read as "no difficulty", **460 people with poor mobility land in the healthy group**, and the mobility hazard ratio drops from 1.65 to 1.43. This project codes them correctly and tests for it.

## Methods

| Step | Choice | Why |
|---|---|---|
| Survey design | Weights, strata and sampling units, with `survey` | NHANES is not a simple random sample |
| Study group | Subset of the full design, not filtered rows | Filtering first gives wrong standard errors |
| Weights | Two-year weights divided by 8 | Eight survey cycles are pooled |
| Age | Top-coded at 80 in every cycle, plus an 80+ flag | Later cycles hide exact ages above 80 |
| 5-year risk | Weighted Kaplan-Meier, 200 survey bootstrap replicates | Confidence intervals respect the design |
| Hazard ratios | Survey-weighted Cox models, three nested sets of confounders | Shows what each block of confounders explains |

**Checks on the self-care result (main hazard ratio 2.21):**

| Check | Hazard ratio (95% CI) |
|---|---|
| Skip the first 2 years, in case illness caused the limitation | 1.98 (1.77 to 2.22) |
| Count "I do not do this activity" as difficulty | 2.28 (2.04 to 2.55) |
| Ages 65 to 79 only, where exact ages are known | 2.12 (1.84 to 2.45) |
| Women | 2.26 (1.96 to 2.62) |
| Men | 2.19 (1.92 to 2.50) |

## Limits

- This shows a link, not a cause. Limitation is partly a sign of illness that the survey does not capture.
- Function and diagnoses are self-reported, once, at the interview.
- People in nursing homes are not in NHANES, so the frailest adults are missing.
- CDC slightly alters some death records in the public file to protect privacy.

## Run it

```bash
Rscript -e 'install.packages(c("dplyr", "haven", "readr", "survey", "survival", "ggplot2", "testthat"))'
Rscript R/download.R        # public files from CDC, about 1 minute
Rscript R/analyze.R         # writes results/
Rscript R/figures.R         # writes figures/
Rscript tests/testthat.R    # tests, no data needed
```

## Files

```
R/functions.R    cohort, coding rules, survey design, models
R/download.R     get the public data
R/analyze.R      all results in this README
R/figures.R      figures
tests/           tests for the coding rules and file reading
results/         every number above, as CSV
```

Data: [NHANES](https://wwwn.cdc.gov/nchs/nhanes/) and the [2019 Public-Use Linked Mortality Files](https://www.cdc.gov/nchs/data-linkage/mortality-public.htm), National Center for Health Statistics.

## Author

Sriraman Gurumanchi · Biomedical Data Scientist & Data Engineer · [GitHub](https://github.com/sriraman3277-coder)
