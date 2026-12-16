# 09_compactness.R
# Compact or scattered? Landscape metrics of built-up land, near-observed epochs.

library(tidyverse)
library(terra)
library(landscapemetrics)

years_all  <- seq(1975, 2030, by = 5)
years_use  <- c(1975, 1990, 2000, 2015, 2020)
thresholds <- c(0.05, 0.10, 0.25, 0.50)   # share of a 100 m cell that must be built
main_t     <- 0.10                        # headline threshold (a judgment call)
small_ha   <- 5                           # "small patch" cut-off in ha (a judgment call)

# --- 1. Inputs ---------------------------------------------------------------
built <- rast("data/interim/built_stack_study.tif")
names(built) <- paste0("built_", years_all)

# --- 2. Metrics for one epoch at one threshold -------------------------------
metric_names <- c("np", "pd", "lpi", "ed", "area_mn", "ca")

metrics_for <- function(year, t) {
  r <- built[[paste0("built_", year)]]
  b <- ifel(r >= t * 10000, 1, 0)       # 1 = built, 0 = not built, NA stays NA
  
  cells_ha <- global(b, "sum", na.rm = TRUE)[[1]]   # 1 cell = 1 ha
  
  m <- calculate_lsm(b, level = "class",
                     what = paste0("lsm_c_", metric_names),
                     directions = 8, progress = FALSE) |>
    filter(class == 1) |>
    select(metric, value) |>
    pivot_wider(names_from = metric, values_from = value)
  
  # Guards: every metric present, and class area equals the built-cell count
  stopifnot(all(metric_names %in% names(m)))
  stopifnot(abs(m$ca - cells_ha) < 0.5)
  
  # Patch sizes (ha): how much built land sits in the biggest / in tiny patches
  p <- lsm_p_area(b, directions = 8) |> filter(class == 1) |> pull(value)
  
  m |> mutate(
    largest_share = max(p) / sum(p),
    small_share   = sum(p[p < small_ha]) / sum(p)
  )
}

# --- 3. Run for every epoch and threshold ------------------------------------
results <- expand_grid(year = years_use, t = thresholds) |>
  mutate(res = map2(year, t, \(y, th) {
    message("Epoch ", y, ", threshold ", th)
    metrics_for(y, th)
  })) |>
  unnest(res)

stopifnot(nrow(results) == length(years_use) * length(thresholds))   # 20 rows

# --- 4. Headline table (main threshold) --------------------------------------
results |>
  filter(t == main_t) |>
  select(year, built_ha = ca, patches = np, per_100ha = pd, largest_pct = lpi,
         largest_share, small_share, edge_m_per_ha = ed, mean_patch_ha = area_mn) |>
  mutate(across(-year, \(x) round(x, 2))) |>
  print()

# Change 1975 to 2020 under every threshold: do they agree on the direction?
# (ratio above 1 = the metric rose; below 1 = it fell)
change_by_threshold <- results |>
  filter(year %in% c(1975, 2020)) |>
  select(year, t, np, largest_share, small_share, ed, area_mn) |>
  pivot_longer(-c(year, t), names_to = "metric", values_to = "value") |>
  pivot_wider(names_from = year, values_from = value, names_prefix = "y") |>
  mutate(ratio_2020_vs_1975 = round(y2020 / y1975, 2)) |>
  select(t, metric, ratio_2020_vs_1975) |>
  pivot_wider(names_from = metric, values_from = ratio_2020_vs_1975)

print(change_by_threshold)

# Do all four thresholds agree on the direction of each metric?
change_by_threshold |>
  summarise(across(-t, \(x) if (all(x > 1)) "rises" else if (all(x < 1)) "falls" else "mixed")) |>
  print()

# --- 5. Chart: six metrics over time, one line per threshold -----------------
labels <- c(np = "Number of patches",
            area_mn = "Mean patch size (ha)",
            largest_share = "Share of built land in largest patch",
            small_share = paste0("Share of built land in patches under ", small_ha, " ha"),
            ed = "Edge density (m per ha of study area)",
            lpi = "Largest patch (% of study area)")

results |>
  select(year, t, all_of(names(labels))) |>
  pivot_longer(-c(year, t), names_to = "metric", values_to = "value") |>
  mutate(metric    = factor(metric, levels = names(labels), labels = labels),
         threshold = factor(paste0(round(100 * t), "%")),
         is_main   = t == main_t) |>
  ggplot(aes(year, value, colour = threshold, linewidth = is_main)) +
  geom_line() +
  geom_point(size = 1.4) +
  facet_wrap(~ metric, scales = "free_y", ncol = 3) +
  scale_linewidth_manual(values = c(`TRUE` = 1.1, `FALSE` = 0.5), guide = "none") +
  scale_colour_viridis_d(option = "magma", end = 0.8, name = "Built if cell is at least") +
  scale_x_continuous(breaks = years_use) +
  scale_y_continuous(labels = scales::comma) +
  labs(title = "Is Accra's built-up land becoming more compact or more scattered?",
       subtitle = "Landscape metrics at four built-up thresholds. Thick line = headline threshold (10%).",
       x = NULL, y = NULL,
       caption = "Data: GHS-BUILT-S R2023A (JRC). Patches use 8-neighbour connectivity. Near-observed epochs only.") +
  theme_minimal(base_size = 10) +
  theme(plot.background = element_rect(fill = "white", colour = NA),
        plot.title.position = "plot",
        plot.title = element_text(face = "bold", size = 12),
        strip.text = element_text(face = "bold", size = 9),
        axis.text.x = element_text(size = 7),
        panel.grid.minor = element_blank(),
        legend.position = "bottom")

ggsave("maps/static/compactness_metrics.png", width = 11, height = 6.5, dpi = 300, bg = "white")

# --- 6. Save -----------------------------------------------------------------
write_csv(results, "reports/landscape_metrics_by_epoch.csv")
message("Saved landscape metrics")

