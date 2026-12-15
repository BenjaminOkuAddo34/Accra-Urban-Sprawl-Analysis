# 08_road_corridors.R
# Is built-up growth concentrated near main roads (OpenStreetMap)?

library(tidyverse)
library(sf)
library(terra)
library(osmdata)

years <- seq(1975, 2030, by = 5)
utm   <- 32630

# --- 1. Download main roads once (cached) ---------------------------------
study <- st_read("data/processed/study_districts.gpkg", quiet = TRUE)

# bounding box in degrees: xmin, ymin, xmax, ymax, padded by 0.05 degrees
bb <- study |> st_transform(4326) |> st_bbox() |> as.numeric()
bb <- bb + c(-0.05, -0.05, 0.05, 0.05)

roads_path <- "data/raw/osm/main_roads.gpkg"

if (!file.exists(roads_path)) {
  message("Downloading main roads from OpenStreetMap (can take a minute)...")
  q <- opq(bbox = bb, timeout = 300) |>
    add_osm_feature(key = "highway", value = c("motorway", "trunk", "primary"))
  osm   <- osmdata_sf(q)
  roads <- osm$osm_lines |> select(any_of(c("osm_id", "name", "ref", "highway")))
  st_write(roads, roads_path, delete_dsn = TRUE, quiet = TRUE)
}

roads <- st_read(roads_path, quiet = TRUE) |> st_transform(utm)

# --- 2. Look at what we got -------------------------------------------------
nrow(roads)
roads |> st_drop_geometry() |> count(highway)
roads |> st_drop_geometry() |> as_tibble() |> count(ref, sort = TRUE) |> print(n = 15)
message("Total length of main roads: ",
        round(sum(as.numeric(st_length(roads))) / 1000), " km")

# --- 3. Cell centres as points (in UTM, so distances are in true metres) ----
built <- rast("data/interim/built_stack_study.tif")
names(built) <- paste0("built_", years)

cells <- as.data.frame(built, xy = TRUE, na.rm = TRUE) |>
  as_tibble() |>
  select(x, y, built_1975, built_2020) |>
  mutate(added = built_2020 - built_1975)

pts <- cells |>
  st_as_sf(coords = c("x", "y"), crs = crs(built)) |>
  st_transform(utm)

# --- 4. Which cells are within 1, 2 and 5 km of a main road? ----------------
road_union <- st_union(roads)        # all roads as one geometry
buffers_km <- c(1, 2, 5)

in_buffer <- map(buffers_km, \(k) {
  lengths(st_intersects(pts, st_buffer(road_union, k * 1000))) > 0
})

# --- 5. Compare the shares ----------------------------------------------------
results <- map2(in_buffer, buffers_km, \(inside, k) {
  tibble(
    buffer_km  = k,
    land       = mean(inside),                                       # share of land
    built_1975 = sum(cells$built_1975[inside]) / sum(cells$built_1975),
    built_2020 = sum(cells$built_2020[inside]) / sum(cells$built_2020),
    growth     = sum(cells$added[inside])      / sum(cells$added)
  )
}) |> list_rbind()

# Checks: shares are between 0 and 1 and rise as the buffer widens
stopifnot(all(results$land >= 0 & results$growth <= 1),
          !is.unsorted(results$land), !is.unsorted(results$growth))

results |>
  mutate(across(-buffer_km, \(x) round(100 * x, 1))) |>
  print()

results |>
  mutate(growth_vs_land = growth / land,           # above 1 = growth favours roads
         growth_vs_1975 = growth / built_1975) |>  # below 1 = less road-hugging than 1975
  select(buffer_km, growth_vs_land, growth_vs_1975) |>
  mutate(across(-buffer_km, \(x) round(x, 2))) |>
  print()


# --- 6. Chart ---------------------------------------------------------------------
results |>
  pivot_longer(-buffer_km, names_to = "measure", values_to = "share") |>
  mutate(
    measure = factor(measure,
                     levels = c("land", "built_1975", "built_2020", "growth"),
                     labels = c("Land area", "Built-up 1975",
                                "Built-up 2020", "Growth 1975-2020")),
    buffer  = factor(paste0("Within ", buffer_km, " km"),
                     levels = paste0("Within ", buffers_km, " km"))
  ) |>
  ggplot(aes(buffer, 100 * share, fill = measure)) +
  geom_col(position = position_dodge(width = 0.8), width = 0.75) +
  geom_text(aes(label = paste0(round(100 * share), "%")),
            position = position_dodge(width = 0.8), vjust = -0.4, size = 3) +
  scale_fill_manual(values = c("grey70", "#fdae61", "#d7301f", "#7f0000")) +
  scale_y_continuous(limits = c(0, 105)) +
  labs(title = "How close to a main road? Land vs buildings vs new growth",
       subtitle = "Share of each measure that lies within a given distance of a motorway, trunk or primary road",
       x = NULL, y = "% of the study area total", fill = NULL,
       caption = "Roads: OpenStreetMap contributors (current network). Built-up: GHS-BUILT-S R2023A.") +
  theme_minimal(base_size = 11) +
  theme(plot.background = element_rect(fill = "white", colour = NA),
        plot.title.position = "plot",
        plot.title = element_text(face = "bold"),
        panel.grid.major.x = element_blank(),
        legend.position = "bottom")

ggsave("maps/static/growth_near_roads.png", width = 9, height = 5.5, dpi = 300, bg = "white")

write_csv(results, "reports/growth_near_roads.csv")
message("Saved road analysis")

