# 05_district_stats.R
# Built-up area per district per epoch, and growth 1975-2020.

library(tidyverse)
library(sf)
library(terra)
library(exactextractr)

years <- seq(1975, 2030, by = 5)

# --- 1. Inputs ---------------------------------------------------------------
built <- rast("data/interim/built_stack_study.tif")
names(built) <- paste0("built_", years)

# Districts in Mollweide (equal-area), so areas and sums are accurate
study <- st_read("data/processed/study_districts.gpkg", quiet = TRUE) |>
  st_transform(crs(built))

district_land <- study |>
  mutate(land_ha = as.numeric(st_area(study)) / 10000) |>
  st_drop_geometry() |>
  select(shapeID, district, region, land_ha)

district_land   # check: 42 rows, with land_ha filled in

# --- 2. Sum built-up area inside each district, for every epoch -------------
raw <- exact_extract(built, study, fun = "sum", append_cols = "shapeID")
head(raw)   # one row per district, one column per epoch

# --- 3. Reshape to one row per district per epoch ---------------------------
by_epoch <- raw |>
  pivot_longer(-shapeID, names_to = "layer", values_to = "built_m2") |>
  mutate(year     = as.integer(str_extract(layer, "\\d{4}")),
         built_ha = built_m2 / 10000) |>
  select(shapeID, year, built_ha) |>
  left_join(district_land, by = "shapeID") |>
  mutate(share_built = built_ha / land_ha)

# --- 4. Validation checks ---------------------------------------------------
stopifnot(nrow(by_epoch) == nrow(study) * length(years))     # no rows missing
stopifnot(!any(is.na(by_epoch$built_ha)))                    # no missing values
stopifnot(all(by_epoch$built_ha <= by_epoch$land_ha * 1.001))# no district over 100% built

# District totals vs the whole-raster totals from Step 4
raster_totals <- read_csv("reports/builtup_total_by_epoch.csv", show_col_types = FALSE) |>
  select(year, raster_ha = built_ha)

compare <- by_epoch |>
  group_by(year) |>
  summarise(districts_ha = sum(built_ha)) |>
  left_join(raster_totals, by = "year") |>
  mutate(diff_pct = 100 * (districts_ha - raster_ha) / raster_ha)

print(compare, n = Inf)
stopifnot(all(abs(compare$diff_pct) < 2))
message("District totals agree with raster totals (within 2%): OK")

# --- 5. Growth 1975-2020 (near-observed epochs only) ------------------------
min_base_ha <- 50    # judgment call: hide % where the 1975 base is smaller than this

growth <- by_epoch |>
  filter(year %in% c(1975, 2020)) |>
  select(shapeID, district, region, land_ha, year, built_ha) |>
  pivot_wider(names_from = year, values_from = built_ha, names_prefix = "ha_") |>
  mutate(
    added_ha    = ha_2020 - ha_1975,
    pct_change  = if_else(ha_1975 >= min_base_ha,
                          100 * (ha_2020 / ha_1975 - 1), NA_real_),
    annual_rate = if_else(ha_1975 >= min_base_ha,
                          100 * ((ha_2020 / ha_1975)^(1 / 45) - 1), NA_real_),
    share_2020  = 100 * ha_2020 / land_ha
  ) |>
  arrange(desc(added_ha)) |>
  mutate(rank = row_number())

growth |>
  select(rank, district, region, ha_1975, ha_2020, added_ha, pct_change, share_2020) |>
  mutate(across(where(is.numeric), \(x) round(x, 1))) |>
  print(n = 15)

# How concentrated is the growth?
top5_share <- sum(head(growth$added_ha, 5)) / sum(growth$added_ha)
message("Top 5 districts account for ", round(100 * top5_share), "% of the 1975-2020 growth")

# --- 6. Chart: districts that added the most built-up land ------------------
growth |>
  slice_head(n = 15) |>
  ggplot(aes(added_ha, fct_reorder(district, added_ha))) +
  geom_col(fill = "#b2182b") +
  scale_x_continuous(labels = scales::comma) +
  labs(title = "Built-up land added by district, 1975 to 2020",
       subtitle = "Top 15 of the study area's districts (GHS-BUILT-S R2023A)",
       x = "Hectares added", y = NULL) +
  theme_minimal()

ggsave("maps/static/district_growth_1975_2020.png", width = 8, height = 6, dpi = 300)

# --- 7. Save ----------------------------------------------------------------
write_csv(by_epoch, "reports/district_builtup_by_epoch.csv")
write_csv(growth,   "reports/district_growth_1975_2020.csv")
message("Saved district tables and chart")

