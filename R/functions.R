# Cohort building: every coding decision lives here so it can be tested.
suppressPackageStartupMessages({
  library(dplyr); library(haven); library(readr); library(survey); library(survival)
})

cycles <- data.frame(year = seq(2003, 2017, 2), suffix = LETTERS[3:10])
components <- c("DEMO", "PFQ", "SMQ", "DIQ", "BPQ", "MCQ")
levels_function <- c("No limitation", "Mobility only", "Household tasks", "Self-care")

# Answers 2, 3, 4 = some difficulty, much difficulty, unable. 5 = "do not do this activity".
has_difficulty <- function(x, count_not_done = FALSE) x %in% (if (count_not_done) 2:5 else 2:4)

# The most severe level of limitation a person reports.
# NHANES skips the walking and stairs questions for people who need special equipment to walk (PFQ054 = 1).
# Reading those blanks as "no difficulty" would put the least mobile people in the healthy group.
function_level <- function(d, count_not_done = FALSE) {
  difficulty <- function(items) {
    Reduce(`|`, lapply(d[paste0("PFQ061", items)], has_difficulty, count_not_done = count_not_done))
  }
  factor(case_when(
    difficulty(c("H", "J", "K", "L")) ~ "Self-care",        # walking between rooms, bed, eating, dressing
    difficulty(c("A", "F", "G")) ~ "Household tasks",       # money, chores, meals
    d$PFQ054 %in% 1 | difficulty(c("B", "C")) ~ "Mobility only", # equipment, quarter mile, 10 steps
    TRUE ~ "No limitation"
  ), levels = levels_function)
}

read_mortality <- function(path) {
  read_fwf(path, fwf_cols(SEQN = c(1, 6), eligible = c(15, 15), died = c(16, 16), months = c(43, 45)),
           col_types = "diid", na = c("", "."))
}

read_cycle <- function(i, folder = "data/raw") {
  y <- cycles$year[i]
  files <- lapply(components, \(f) zap_labels(read_xpt(file.path(folder, sprintf("%s_%s.xpt", f, cycles$suffix[i])))))
  mort <- read_mortality(file.path(folder, sprintf("NHANES_%d_%d_MORT_2019_PUBLIC.dat", y, y + 1)))
  keep <- c("SEQN", "RIDAGEYR", "RIAGENDR", "RIDRETH1", "DMDEDUC2", "INDFMPIR", "WTINT2YR", "SDMVSTRA", "SDMVPSU",
            "PFQ054", paste0("PFQ061", c("A", "B", "C", "F", "G", "H", "J", "K", "L")),
            "SMQ020", "SMQ040", "DIQ010", "BPQ020", paste0("MCQ160", c("B", "C", "E", "F", "G", "K")), "MCQ220")
  Reduce(\(a, b) left_join(a, b, by = "SEQN"), c(files, list(mort))) |>
    select(all_of(keep), eligible, died, months) |>
    mutate(cycle = paste0(y, "-", y + 1))
}

add_variables <- function(d) {
  yes <- \(...) as.integer(Reduce(`|`, lapply(list(...), \(x) x %in% 1)))
  d |> mutate(
    weight = WTINT2YR / nrow(cycles),            # eight 2-year cycles pooled
    age = pmin(RIDAGEYR, 80),                    # later cycles top-code at 80, so all cycles are aligned
    age_80plus = as.integer(RIDAGEYR >= 80),
    sex = factor(RIAGENDR, 1:2, c("Male", "Female")),
    race = relevel(factor(RIDRETH1, 1:5, c("Mexican American", "Other Hispanic", "White", "Black", "Other")), "White"),
    education = factor(case_when(DMDEDUC2 %in% 1:2 ~ "Less than high school", DMDEDUC2 == 3 ~ "High school",
                                 DMDEDUC2 %in% 4:5 ~ "Some college or more", TRUE ~ "Unknown")),
    income = factor(case_when(is.na(INDFMPIR) ~ "Unknown", INDFMPIR < 1.3 ~ "Low", INDFMPIR < 3.5 ~ "Middle",
                              TRUE ~ "High")),
    smoking = factor(case_when(SMQ020 %in% 1 & SMQ040 %in% 1:2 ~ "Current", SMQ020 %in% 1 ~ "Former",
                               TRUE ~ "Never"), c("Never", "Former", "Current")),
    diabetes = yes(DIQ010), hypertension = yes(BPQ020), heart_failure = yes(MCQ160B),
    coronary_disease = yes(MCQ160C, MCQ160E), stroke = yes(MCQ160F), lung_disease = yes(MCQ160G, MCQ160K),
    cancer = yes(MCQ220),
    limitation = function_level(d),
    limitation_strict = function_level(d, count_not_done = TRUE),
    years = months / 12,
    in_study = RIDAGEYR >= 65 & eligible %in% 1 & !is.na(months)
  )
}

# The design uses everyone interviewed; the study group is then a subset. Dropping people first would
# lose sampling units and give standard errors that are wrong.
make_design <- function(d) {
  options(survey.lonely.psu = "adjust")
  svydesign(ids = ~SDMVPSU, strata = ~SDMVSTRA, weights = ~weight, nest = TRUE, data = d)
}

formulas <- local({
  m1 <- Surv(years, died) ~ limitation + age + age_80plus + sex
  m2 <- update(m1, . ~ . + race + education + income + smoking + cycle)
  m3 <- update(m2, . ~ . + diabetes + hypertension + heart_failure + coronary_disease + stroke + lung_disease + cancer)
  list("Age and sex" = m1, "+ social factors, smoking" = m2, "+ chronic conditions" = m3)
})

hazard_ratios <- function(formula, design, label) {
  fit <- svycoxph(formula, design = design)
  i <- grep("^limitation", names(coef(fit)))
  ci <- confint(fit)[i, , drop = FALSE]
  data.frame(model = label, level = sub("^limitation(_strict)?", "", names(coef(fit))[i]), hr = exp(coef(fit)[i]),
             lo = exp(ci[, 1]), hi = exp(ci[, 2]), row.names = NULL)
}
