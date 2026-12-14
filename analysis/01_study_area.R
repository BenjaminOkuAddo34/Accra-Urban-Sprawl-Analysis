# 01_study_area.R
# Load Ghana's regions and districts (geoBoundaries) and map them.

library(tidyverse)
library(sf)


adm1_path <- "data/raw/boundaries/gha_adm1.geojson"
adm2_path <- "data/raw/boundaries/gha_adm2.geojson"


regions   <- st_read(adm1_path)
districts <- st_read(adm2_path)

nrow(regions)      
nrow(districts)    

names(districts)   # column names
st_crs(districts)  # coordinate system: expect WGS 84 (EPSG:4326)

regions |> pull(shapeName)   # the exact spelling of each region name

ggplot(regions) +
  geom_sf(fill = "grey95", colour = "grey40") +
  geom_sf_text(aes(label = shapeName), size = 2.5) +
  labs(title = "Ghana's 16 regions (geoBoundaries)") +
  theme_void()

# --- Reproject to UTM zone 30N (metres) ---------------------------------
utm <- 32630

regions_utm <- regions |>
  st_transform(utm) |>
  select(region = shapeName)

districts_utm <- districts |>
  st_transform(utm) |>
  select(shapeID, district = shapeName, ADM1_NAME)

# --- Tag each district with its region ----------------------------------
district_regions <- districts_utm |>
  st_point_on_surface() |>      # one point guaranteed to sit inside each district
  st_join(regions_utm) |>       # which region polygon contains that point?
  st_drop_geometry() |>         # keep only the table
  select(shapeID, region)

districts_utm <- districts_utm |>
  left_join(district_regions, by = "shapeID")

# --- Checks ----------------------------------------------------------------
sum(is.na(districts_utm$region))             # expect 0: every district matched

districts_utm |>
  st_drop_geometry() |>
  as_tibble() |>
  count(region, ADM1_NAME) |>
  print(n = Inf)

# --- Study area ------------------------------------------------------------
accra_centre <- st_sfc(st_point(c(-0.205, 5.550)), crs = 4326) |>   # Accra Central, approx.
  st_transform(utm)

districts_utm <- districts_utm |>
  mutate(dist_km = as.numeric(
    st_distance(st_point_on_surface(geometry), accra_centre)
  ) / 1000)

max_km <- 60   # judgment call: change it and re-run to see the effect

study_districts <- districts_utm |>
  filter(
    str_detect(region, "Greater Accra") |
      (str_detect(region, "Central|Eastern") & dist_km <= max_km)
  )

study_districts |>
  st_drop_geometry() |>
  as_tibble() |>
  arrange(region, dist_km) |>
  select(region, district, dist_km) |>
  print(n = Inf)

ggplot() +
  geom_sf(data = filter(regions_utm, str_detect(region, "Greater Accra|Central|Eastern")),
          fill = "grey95", colour = "grey50", linewidth = 0.6) +
  geom_sf(data = study_districts, aes(fill = region),
          colour = "white", linewidth = 0.2, alpha = 0.8) +
  geom_sf(data = accra_centre, shape = 21, size = 3, fill = "red") +
  labs(title = "Study area: Greater Accra and nearby districts",
       subtitle = paste0("Central and Eastern districts within ", max_km, " km of central Accra"),
       fill = NULL) +
  theme_void()

st_write(study_districts, "data/processed/study_districts.gpkg", delete_dsn = TRUE)
