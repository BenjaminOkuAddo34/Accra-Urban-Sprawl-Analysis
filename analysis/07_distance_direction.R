# 07_distance_direction.R
# Built-up area by distance band and compass sector from central Accra.

library(tidyverse)
library(sf)
library(terra)
library(patchwork)

years      <- seq(1975, 2030, by = 5)
years_show <- c(1975, 1990, 2000, 2015, 2020)
utm        <- 32630

# --- 1. Every cell in the study area as a table -----------------------------
built <- rast("data/interim/built_stack_study.tif")
names(built) <- paste0("built_", years)

cells <- as.data.frame(built, xy = TRUE, na.rm = TRUE) |> as_tibble()
nrow(cells)    # one row per 100 m cell inside the study districts

# --- 2. Distance and bearing from central Accra (measured in metres, UTM) ----
xy_utm <- cells |>
  select(x, y) |>
  st_as_sf(coords = c("x", "y"), crs = crs(built)) |>
  st_transform(utm) |>
  st_coordinates()

centre <- st_sfc(st_point(c(-0.205, 5.550)), crs = 4326) |>
  st_transform(utm) |>
  st_coordinates()

dx <- xy_utm[, "X"] - centre[1, "X"]
dy <- xy_utm[, "Y"] - centre[1, "Y"]

cells <- cells |>
  mutate(
    dist_km = sqrt(dx^2 + dy^2) / 1000,
    bearing = (atan2(dx, dy) * 180 / pi) %% 360,      # 0 = north, 90 = east
    band_km = pmin(floor(dist_km / 5) * 5, 70),       # 5 km bands, last one is 70+
    sector  = cut((bearing + 22.5) %% 360, breaks = seq(0, 360, by = 45),
                  right = FALSE,
                  labels = c("N", "NE", "E", "SE", "S", "SW", "W", "NW"))
  )

# --- 3. Checks ------------------------------------------------------------------
stopifnot(!anyNA(cells$sector), !anyNA(cells$band_km))
summary(cells$dist_km)            # nearest and farthest cell from the centre
cells |> count(sector)            # cells per direction (the south is sea)

# --- 4. Summaries by distance band and by sector --------------------------------
# Each cell is 100 m x 100 m = 1 ha, so counting cells gives land area in ha.
summarise_by <- function(data, group) {
  data |>
    group_by({{ group }}) |>
    summarise(land_ha = n(),
              across(starts_with("built_"), \(v) sum(v) / 10000),
              .groups = "drop") |>
    pivot_longer(starts_with("built_"), names_to = "layer", values_to = "built_ha") |>
    mutate(year = as.integer(str_extract(layer, "\\d{4}")),
           share_built = built_ha / land_ha) |>
    select(-layer)
}

by_band   <- summarise_by(cells, band_km)
by_sector <- summarise_by(cells, sector)

# Do the bands and sectors add back up to the whole-raster totals from Step 4?
raster_totals <- read_csv("reports/builtup_total_by_epoch.csv", show_col_types = FALSE) |>
  select(year, raster_ha = built_ha)

by_band |>
  group_by(year) |>
  summarise(bands_ha = sum(built_ha)) |>
  left_join(raster_totals, by = "year") |>
  mutate(diff_pct = 100 * (bands_ha - raster_ha) / raster_ha) |>
  pull(diff_pct) |>
  abs() |> max() |> (\(d) stopifnot(d < 1))()
message("Distance bands add up to the raster totals (within 1%): OK")

# --- 5. Headline numbers ------------------------------------------------------------
cells <- cells |> mutate(added_m2 = built_2020 - built_1975)

n_lost <- sum(cells$added_m2 < 0)
message("Cells where built-up area FELL 1975-2020: ", n_lost,
        " (", round(100 * n_lost / nrow(cells), 1), "% of cells)")

wmedian <- function(d, w) {       # median distance, weighted by built-up area
  o <- order(d); d <- d[o]; w <- w[o]
  d[which(cumsum(w) >= sum(w) / 2)[1]]
}

growth_w <- pmax(cells$added_m2, 0)   # growth only, ignoring cells that lost area

tibble(
  what      = c("Built-up land in 1975", "Built-up land in 2020", "Land added 1975-2020"),
  median_km = c(wmedian(cells$dist_km, cells$built_1975),
                wmedian(cells$dist_km, cells$built_2020),
                wmedian(cells$dist_km, growth_w))
) |> print()

tibble(beyond_km = c(10, 20, 30),
       pct_of_growth = sapply(beyond_km, \(k) 100 * sum(growth_w[cells$dist_km > k]) / sum(growth_w))) |>
  print()

# --- 6. Charts: distance -------------------------------------------------------
max_band <- 55    # last full 5 km band inside the 60 km selection (55-60 km)

by_band_plot <- by_band |> filter(band_km <= max_band)

base_theme <- theme_minimal(base_size = 11) +
  theme(plot.background = element_rect(fill = "white", colour = NA),
        plot.title.position = "plot",
        plot.title = element_text(face = "bold"),
        panel.grid.minor = element_blank())

p_share <- by_band_plot |>
  filter(year %in% years_show) |>
  ggplot(aes(band_km + 2.5, 100 * share_built, colour = factor(year))) +
  geom_line(linewidth = 0.8) +
  geom_point(size = 1.3) +
  scale_colour_viridis_d(option = "magma", end = 0.85) +
  labs(title = "Share of land built up, by distance from centre",
       x = "Distance from central Accra (km)",
       y = "% of land in the band that is built up", colour = NULL) +
  base_theme +
  theme(legend.position = "bottom")

p_added <- by_band_plot |>
  filter(year %in% c(1975, 2020)) |>
  select(band_km, year, built_ha) |>
  pivot_wider(names_from = year, values_from = built_ha, names_prefix = "y") |>
  mutate(added_ha = y2020 - y1975) |>
  ggplot(aes(band_km + 2.5, added_ha)) +
  geom_col(width = 4.5, fill = "#b2182b") +
  scale_y_continuous(labels = scales::comma) +
  labs(title = "Land added, 1975 to 2020",
       x = "Distance from central Accra (km)", y = "Hectares added") +
  base_theme

p_dist <- p_share + p_added +
  plot_annotation(
    caption = "Data: GHS-BUILT-S R2023A (JRC). Bands beyond 60 km are omitted because the study area is cut at the 60 km district selection.")

ggsave("maps/static/growth_by_distance.png", p_dist,
       width = 11, height = 5, dpi = 300, bg = "white")

# --- 7. Chart: direction (rose with values on the bars) ----------------------
by_sector_added <- by_sector |>
  filter(year %in% c(1975, 2020)) |>
  select(sector, land_ha, year, built_ha) |>
  pivot_wider(names_from = year, values_from = built_ha, names_prefix = "y") |>
  mutate(added_ha = y2020 - y1975,
         multiple = y2020 / y1975)

print(by_sector_added)

p_rose <- by_sector_added |>
  mutate(label = if_else(added_ha > 1000,
                         paste0(scales::comma(round(added_ha)), " ha\n",
                                round(multiple, 1), "x"), "")) |>
  ggplot(aes(sector, added_ha)) +
  geom_col(fill = "#b2182b", width = 0.95) +
  geom_text(aes(y = added_ha + 1300, label = label),
            size = 3, fontface = "bold", lineheight = 0.9) +
  coord_polar(start = -pi / 8) +
  scale_y_continuous(limits = c(0, 10000)) +
  labs(title = "Built-up land added by direction, 1975 to 2020",
       subtitle = "Hectares added and growth multiple, per 45-degree sector (south is the sea)",
       x = NULL, y = NULL) +
  base_theme +
  theme(axis.text.y = element_blank(),
        axis.text.x = element_text(face = "bold", size = 11))

ggsave("maps/static/growth_by_direction.png", p_rose,
       width = 6.5, height = 6.5, dpi = 300, bg = "white")

# --- 8. Save tables -----------------------------------------------------------------------
write_csv(by_band,   "reports/builtup_by_distance_band.csv")
write_csv(by_sector, "reports/builtup_by_sector.csv")
message("Saved distance and direction tables and charts")

