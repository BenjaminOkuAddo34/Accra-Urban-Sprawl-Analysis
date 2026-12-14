# 04_stack_epochs.R
# Crop every GHSL epoch (1975-2030) to the study area, stack them into one
# multi-layer raster, and total the built-up area per epoch.

library(tidyverse)
library(sf)
library(terra)

years <- seq(1975, 2030, by = 5)

# --- 1. Study area in the raster's CRS (Mollweide, equal-area) ------------
study <- st_read("data/processed/study_districts.gpkg", quiet = TRUE)

first_tile <- list.files("data/raw/ghsl", pattern = "E1975_.*\\.tif$",
                         full.names = TRUE)[1]
moll    <- crs(rast(first_tile))
study_v <- vect(st_transform(study, moll))

# --- 2. A function that loads one epoch, cropped --------------------------
load_epoch <- function(year) {
  files <- list.files("data/raw/ghsl",
                      pattern = paste0("E", year, "_.*\\.tif$"),
                      full.names = TRUE)
  if (length(files) != 2) {
    stop("Expected 2 tiles for ", year, ", found ", length(files))
  }
  r <- vrt(files) |> crop(study_v, mask = TRUE)
  names(r) <- paste0("built_", year)
  message("Loaded ", year)
  r
}

# --- 3. Load all epochs and stack them ------------------------------------
layers <- map(years, load_epoch)     # a list of 12 rasters
built  <- rast(layers)               # one raster with 12 layers
built

# --- 4. Checks --------------------------------------------------------------
stopifnot(nlyr(built) == 12)

max_by_layer <- global(built, "max", na.rm = TRUE)[[1]]
stopifnot(all(max_by_layer <= 10000))
message("All layers: max cell value <= 10,000 m²: OK")

# --- 5. Total built-up area per epoch -------------------------------------
totals <- tibble(
  year     = years,
  built_ha = global(built, "sum", na.rm = TRUE)[[1]] / 10000
) |>
  mutate(
    status = case_when(
      year %in% c(1975, 1990, 2000, 2015, 2020) ~ "Near-observed",
      year %in% c(2025, 2030)                    ~ "Projected",
      TRUE                                       ~ "Interpolated"
    ),
    change_ha = built_ha - lag(built_ha),
    growth_pct_per_year = 100 * ((built_ha / lag(built_ha))^(1 / 5) - 1)
  )

print(totals, n = Inf)

# Consistency check against Step 2 (2020 should match exactly)
ha_2020_step2 <- global(rast("data/interim/built_2020_study.tif"),
                        "sum", na.rm = TRUE)[[1]] / 10000
stopifnot(abs(totals$built_ha[totals$year == 2020] - ha_2020_step2) < 1)
message("2020 total matches Step 2: OK")

# Does built-up area ever fall between epochs?
message("Epoch steps where built-up area decreased: ", sum(totals$change_ha < 0, na.rm = TRUE))

# --- 6. Growth chart --------------------------------------------------------
ggplot(totals, aes(year, built_ha)) +
  geom_line(colour = "grey60") +
  geom_point(aes(colour = status), size = 3) +
  scale_y_continuous(labels = scales::comma) +
  scale_colour_manual(values = c("Near-observed" = "#b2182b",
                                 "Interpolated"  = "#ef8a62",
                                 "Projected"     = "grey50")) +
  labs(title = "Built-up area in the Accra study area, 1975-2030",
       subtitle = "GHS-BUILT-S R2023A. Only some epochs are close to observations.",
       x = NULL, y = "Built-up area (hectares)", colour = NULL) +
  theme_minimal()

ggsave("maps/static/builtup_total_by_epoch.png", width = 8, height = 5, dpi = 300)

# --- 7. Save for later scripts ----------------------------------------------
writeRaster(built, "data/interim/built_stack_study.tif",
            overwrite = TRUE, datatype = "INT2U")
write_csv(totals, "reports/builtup_total_by_epoch.csv")
message("Saved raster stack, chart and totals table")

