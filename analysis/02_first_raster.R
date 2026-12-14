# 02_first_raster.R
# Load the GHSL 2020 built-up surface (R2023A, 100 m, Mollweide),
# crop it to the study area, check it, and save it.

library(tidyverse)
library(sf)
library(terra)

# --- 1. Study area ------------------------------------------------------
study <- st_read("data/processed/study_districts.gpkg", quiet = TRUE)
message("Study districts: ", nrow(study))

# --- 2. Find and combine the 2020 tiles ---------------------------------
files_2020 <- list.files("data/raw/ghsl", pattern = "E2020.*\\.tif$",
                         full.names = TRUE, recursive = TRUE)
print(basename(files_2020))

if (length(files_2020) != 2) {
  stop("Expected 2 tiles for 2020 (R9_C18 and R9_C19), found ",
       length(files_2020), ". Check data/raw/ghsl/.")
}

ghsl_2020 <- vrt(files_2020)
names(ghsl_2020) <- "built_2020"

# --- 3. Match CRS and check the tiles cover the study area --------------
study_moll <- st_transform(study, crs(ghsl_2020))   # Mollweide = equal-area
study_v    <- vect(study_moll)

covers <- xmin(ghsl_2020) <= xmin(study_v) &&
  xmax(ghsl_2020) >= xmax(study_v) &&
  ymin(ghsl_2020) <= ymin(study_v) &&
  ymax(ghsl_2020) >= ymax(study_v)

if (!covers) stop("The tiles do not fully cover the study area.")
message("Tiles cover the study area: OK")

# --- 4. Crop and mask ----------------------------------------------------
built_2020 <- crop(ghsl_2020, study_v, mask = TRUE)
print(built_2020)

# --- 5. Sanity checks ----------------------------------------------------
max_m2 <- global(built_2020, "max", na.rm = TRUE)[[1]]
if (max_m2 > 10000) stop("A cell has more than 10,000 m² built-up, which is impossible.")
message("Max built-up per cell: ", max_m2, " m² (limit 10,000): OK")

# --- 6. Headline numbers ---------------------------------------------------
built_ha <- global(built_2020, "sum", na.rm = TRUE)[[1]] / 10000   # m² to ha
land_ha  <- sum(expanse(study_v, unit = "ha"))

message("Built-up area 2020: ", format(round(built_ha), big.mark = ","), " ha")
message("Study area land:    ", format(round(land_ha),  big.mark = ","), " ha")
message("Share built-up:     ", round(100 * built_ha / land_ha, 1), "%")

# --- 7. Quick map ---------------------------------------------------------
plot(built_2020,
     col  = hcl.colors(100, "YlOrRd", rev = TRUE),
     main = "Built-up surface 2020 (m² per 100 m cell)",
     axes = FALSE)
plot(study_v, add = TRUE, border = "grey40", lwd = 0.5)

# --- 8. Save for later scripts --------------------------------------------
writeRaster(built_2020, "data/interim/built_2020_study.tif", overwrite = TRUE)
message("Saved: data/interim/built_2020_study.tif")
