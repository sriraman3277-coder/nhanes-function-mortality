# Run the full analysis and save every number used in the README.
# Usage: Rscript R/analyze.R
source("R/functions.R")
dir.create("results", showWarnings = FALSE)

d <- bind_rows(lapply(seq_len(nrow(cycles)), read_cycle)) |> add_variables()
design <- make_design(d)
older <- subset(design, in_study)
people <- filter(d, in_study)

# 1. Who is in the study
flow <- data.frame(step = c("Interviewed 2003-2018", "Age 65 or older", "Linked to death records"),
                   n = c(nrow(d), sum(d$RIDAGEYR >= 65), nrow(people)))
write_csv(flow, "results/flow.csv")

share <- svymean(~limitation, older)
by_level <- people |> group_by(limitation) |> summarise(people = n(), deaths = sum(died), .groups = "drop") |>
  mutate(weighted_percent = 100 * as.numeric(share),
         lo = 100 * confint(share)[, 1], hi = 100 * confint(share)[, 2])
chars <- svyby(~I(RIDAGEYR >= 80) + I(sex == "Female") + diabetes + heart_failure + stroke, ~limitation, older, svymean) |>
  as.data.frame() |> select(!starts_with("se") & !ends_with("FALSE"))
write_csv(by_level, "results/groups.csv")
write_csv(chars, "results/characteristics.csv")

# 2. Death within 5 years: design-based Kaplan-Meier
km <- svykm(Surv(years, died) ~ limitation, design = older)
at <- function(k, t) k$surv[max(which(k$time <= t))]
curve <- bind_rows(lapply(names(km), \(n) data.frame(level = n, years = km[[n]]$time, alive = km[[n]]$surv)))
write_csv(filter(curve, years <= 10), "results/survival_curves.csv")

# Confidence intervals from a survey bootstrap that resamples sampling units, not people.
set.seed(7)
boot <- as.svrepdesign(older, type = "subbootstrap", replicates = 200)
five <- withReplicates(boot, function(w, data) {
  sapply(levels_function, \(l) {
    s <- data$limitation == l & w > 0
    f <- survfit(Surv(years, died) ~ 1, data = data[s, ], weights = w[s])
    100 * (1 - summary(f, times = 5)$surv)
  })
})
five <- data.frame(level = levels_function, died_5y = as.numeric(five), se = as.numeric(SE(five))) |>
  mutate(lo = died_5y - 1.96 * se, hi = died_5y + 1.96 * se, check_svykm = sapply(km[levels_function], \(k) 100 * (1 - at(k, 5))))
write_csv(five, "results/five_year_mortality.csv")

# 3. Hazard ratios, adding one block of confounders at a time
main <- bind_rows(Map(hazard_ratios, formulas, list(older), names(formulas)))
write_csv(main, "results/hazard_ratios.csv")

# 4. Does the answer survive different choices?
full <- formulas[[3]]
early_removed <- update(subset(older, years > 2), years2 = years - 2)
sensitivity <- bind_rows(
  hazard_ratios(full, older, "Main analysis"),
  hazard_ratios(update(full, Surv(years2, died) ~ .), early_removed, "Skip first 2 years (reverse causation)"),
  hazard_ratios(update(full, . ~ . - limitation + limitation_strict), older, "Count 'do not do this' as difficulty"),
  hazard_ratios(update(full, . ~ . - age_80plus), subset(older, RIDAGEYR < 80), "Ages 65 to 79 only (exact ages)"),
  hazard_ratios(update(full, . ~ . - sex), subset(older, sex == "Female"), "Women"),
  hazard_ratios(update(full, . ~ . - sex), subset(older, sex == "Male"), "Men")
)
write_csv(sensitivity, "results/sensitivity.csv")

# Proportional hazards: compare the effect in the first 5 years with the effect afterwards.
before <- update(older, died5 = as.integer(died == 1 & years <= 5), years5 = pmin(years, 5))
# Later cycles have almost no follow-up past year 5, so they cannot inform the second period.
after <- update(subset(older, years > 5 & cycle <= "2011-2012"), years_after = years - 5)
periods <- bind_rows(
  hazard_ratios(update(full, Surv(years5, died5) ~ .), before, "Years 0 to 5"),
  hazard_ratios(update(full, Surv(years_after, died) ~ .), after, "After year 5")
)
write_csv(periods, "results/hazard_ratios_by_period.csv")

# 5. What goes wrong if the skip pattern is ignored
naive <- d |> mutate(limitation = function_level(mutate(d, PFQ054 = 2)))
n_moved <- sum(people$limitation == "Mobility only" & filter(naive, in_study)$limitation == "No limitation")
naive_hr <- hazard_ratios(full, subset(make_design(naive), in_study), "Skip pattern ignored")
write_csv(mutate(naive_hr, people_misclassified = n_moved), "results/skip_pattern_error.csv")

# 6. Trend across survey cycles
trend <- svyby(~I(limitation != "No limitation"), ~cycle, older, svymean) |> as.data.frame()
trend <- data.frame(cycle = trend$cycle, percent = 100 * trend[[3]], se = 100 * trend[[5]])
write_csv(trend, "results/trend.csv")

pop <- as.numeric(svytotal(~I(as.numeric(in_study)), older))
median_fu <- with(people, median(years)); max_fu <- max(people$years)
writeLines(c(sprintf("weighted_population_millions,%.1f", pop / 1e6), sprintf("median_followup_years,%.1f", median_fu),
             sprintf("max_followup_years,%.1f", max_fu), sprintf("deaths,%d", sum(people$died)),
             sprintf("age_80_plus,%d", sum(people$age_80plus))), "results/summary.csv")
for (f in list.files("results", "csv$", full.names = TRUE)) if (!grepl("curves", f)) { cat("\n==", f, "\n"); cat(readLines(f), sep = "\n") }
