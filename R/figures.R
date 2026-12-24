# Draw the README figures from the saved results. Usage: Rscript R/figures.R
suppressPackageStartupMessages({ library(ggplot2); library(dplyr); library(readr) })
lv <- c("No limitation", "Mobility only", "Household tasks", "Self-care")
# One hue, light to dark: the groups are ordered by severity.
shade <- setNames(c("#84b9f3", "#338ced", "#1b64be", "#0e3d7e"), lv)
look <- theme_minimal(base_size = 12) + theme(
  panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = "#e6e6e6", linewidth = 0.4),
  plot.title = element_text(face = "bold", colour = "#191919"), plot.title.position = "plot",
  axis.title = element_text(colour = "#666666"), axis.text = element_text(colour = "#666666"),
  plot.subtitle = element_text(colour = "#666666"), legend.title = element_blank())
dir.create("figures", showWarnings = FALSE)

curves <- read_csv("results/survival_curves.csv", show_col_types = FALSE) |> mutate(level = factor(level, lv))
ends <- curves |> group_by(level) |> slice_max(years, n = 1, with_ties = FALSE) |> ungroup()
p <- ggplot(curves, aes(years, 100 * alive, colour = level)) +
  geom_step(linewidth = 0.9) +
  geom_text(data = ends, aes(x = 10.15, label = sprintf("%s, %.0f%%", level, 100 * alive)), hjust = 0,
            colour = "#191919", size = 3.7, nudge_y = c(0, -2.6, 2.6, -0.5)) +
  scale_colour_manual(values = shade) + scale_x_continuous(breaks = seq(0, 10, 2)) +
  coord_cartesian(xlim = c(0, 10), ylim = c(0, 100), clip = "off") +
  labs(title = "Survival falls as daily limitations become more severe",
       subtitle = "US adults 65+, survey weighted, not adjusted for age",
       x = "Years since interview", y = "Alive (%)") +
  look + theme(legend.position = "none", panel.grid.major.x = element_blank(), plot.margin = margin(10, 150, 10, 10))
ggsave("figures/survival.png", p, width = 8, height = 4.5, dpi = 160, bg = "white")

hr <- read_csv("results/hazard_ratios.csv", show_col_types = FALSE) |>
  mutate(level = factor(level, rev(lv[-1])), model = factor(model, unique(model)))
p <- ggplot(hr, aes(hr, level)) +
  geom_vline(xintercept = 1, colour = "#666666", linewidth = 0.5) +
  geom_linerange(aes(xmin = lo, xmax = hi), colour = "#257de0", linewidth = 0.9) +
  geom_point(colour = "#257de0", size = 3) +
  geom_text(aes(label = sprintf("%.2f", hr)), vjust = -1, size = 3.4, colour = "#191919") +
  facet_wrap(~model) + scale_x_log10(breaks = c(1, 1.5, 2, 3), limits = c(0.95, 3.3)) +
  labs(title = "The link shrinks but stays after adjustment",
       subtitle = "Hazard ratio for death compared with people with no limitation (95% CI)", x = "Hazard ratio (log scale)", y = NULL) +
  look + theme(panel.grid.major.y = element_blank(), axis.text.y = element_text(colour = "#191919"),
               strip.text = element_text(face = "bold", hjust = 0), panel.spacing = unit(1.2, "lines"))
ggsave("figures/hazard_ratios.png", p, width = 9, height = 3.4, dpi = 160, bg = "white")
