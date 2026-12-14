# 06_small_multiples.R
# Map the built-up footprint at the five near-observed epochs, side by side.

library(tidyverse)
library(sf)
library(terra)

years_show <- c(1975, 1990, 2000, 2015, 2020)

# --- 1. Inputs ---------------------------------------------------------------
built <- rast("data/interim/built_stack_study.tif")
names(built) <- paste0("built_", seq(1975, 2030, by = 5))

study <- st_read("data/processed/study_districts.gpkg", quiet = TRUE) |>
  st_transform(crs(built))      # same CRS as the raster, so layers line up

# --- 2. Raster cells to a table ----------------------------------------------
cells <- built[[paste0("built_", years_show)]] |>
  as.data.frame(xy = TRUE, na.rm = TRUE) |>
  pivot_longer(starts_with("built_"), names_to = "layer", values_to = "built_m2") |>
  filter(built_m2 > 0) |>
  mutate(
    year    = as.integer(str_extract(layer, "\\d{4}")),
    frac    = built_m2 / 10000,                    # share of the 100 m cell that is built
    density = cut(frac, breaks = c(0, 0.1, 0.5, 1),
                  labels = c("Sparse (under 10% of cell)",
                             "Mixed (10-50%)",
                             "Dense (over 50%)"))
  )

cells |> count(year)             # cells with any built-up land, per epoch

# --- 3. Labels for key places (drawn in the 2020 panel only) ----------------
places <- tibble(
  name = c("Accra", "Tema", "Kasoa", "Nsawam"),
  lon  = c(-0.205,   0.017, -0.417,  -0.350),
  lat  = c( 5.550,   5.667,  5.534,   5.808),
  year = 2020
) |>
  st_as_sf(coords = c("lon", "lat"), crs = 4326) |>
  st_transform(crs(built))

# --- 3. Labels for key places (drawn in the 2020 panel only) ----------------
places <- tibble(
  name = c("Accra", "Tema", "Kasoa", "Nsawam"),
  lon  = c(-0.205,   0.017, -0.417,  -0.350),
  lat  = c( 5.550,   5.667,  5.534,   5.808),
  year = 2020
) |>
  st_as_sf(coords = c("lon", "lat"), crs = 4326) |>
  st_transform(crs(built))

# --- 4. One map function, two styles -----------------------------------------
make_map <- function(bg, fg, muted, palette, outline, label_fill) {
  ggplot() +
    geom_tile(data = cells, aes(x, y, fill = density), width = 100, height = 100) +
    geom_sf(data = study, fill = NA, colour = outline, linewidth = 0.15) +
    geom_sf(data = places, shape = 21, size = 1.6, fill = fg, colour = bg, stroke = 0.6) +
    geom_sf_label(data = places, aes(label = name), size = 2.6, fontface = "bold",
                  colour = fg, fill = alpha(label_fill, 0.8),
                  label.size = 0, nudge_y = 6000) +
    facet_wrap(~ year, ncol = 3) +
    scale_fill_manual(values = palette) +
    coord_sf(datum = NA) +
    labs(title = "Accra's built-up footprint, 1975 to 2020",
         subtitle = "Near-observed epochs only. Each 100 m cell is classed by how much of it is built.",
         fill = NULL,
         caption = "Data: GHS-BUILT-S R2023A (JRC). District boundaries: geoBoundaries.") +
    theme_void() +
    theme(
      plot.background = element_rect(fill = bg, colour = NA),
      plot.title.position = "plot",
      plot.title    = element_text(face = "bold", size = 13, colour = fg, margin = margin(b = 3)),
      plot.subtitle = element_text(size = 9, colour = muted, margin = margin(b = 12)),
      plot.caption  = element_text(size = 7, colour = muted),
      plot.margin   = margin(12, 12, 8, 12),
      strip.text    = element_text(face = "bold", size = 10, colour = fg, margin = margin(b = 3)),
      legend.position        = "inside",
      legend.position.inside = c(0.83, 0.22),
      legend.direction       = "vertical",
      legend.text            = element_text(size = 8, colour = fg)
    )
}

# --- 5. Draw and save both versions -------------------------------------------
map_light <- make_map(bg = "white", fg = "grey10", muted = "grey35",
                      palette = c("#fdd49e", "#ef6548", "#7f0000"),
                      outline = "grey75", label_fill = "white")

map_dark <- make_map(bg = "#0d0d0d", fg = "grey92", muted = "grey65",
                     palette = c("#7a3410", "#f0662a", "#ffd479"),
                     outline = "grey25", label_fill = "black")

ggsave("maps/static/builtup_small_multiples_light.png", map_light,
       width = 11, height = 6.5, dpi = 300, bg = "white")
ggsave("maps/static/builtup_small_multiples_dark.png", map_dark,
       width = 11, height = 6.5, dpi = 300, bg = "#0d0d0d")

