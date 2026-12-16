# 10_animation.R
# Animated map of built-up land, 1975-2030: one PNG per epoch, stitched into a GIF.

library(tidyverse)
library(sf)
library(terra)
library(gifski)

years <- seq(1975, 2030, by = 5)

# --- 1. Inputs ---------------------------------------------------------------
built <- rast("data/interim/built_stack_study.tif")
names(built) <- paste0("built_", years)

study <- st_read("data/processed/study_districts.gpkg", quiet = TRUE) |>
  st_transform(crs(built))

totals <- read_csv("reports/builtup_total_by_epoch.csv", show_col_types = FALSE) |>
  select(year, built_ha, status)

places <- tibble(
  name = c("Accra", "Tema", "Kasoa", "Nsawam"),
  lon  = c(-0.205,   0.017, -0.417,  -0.350),
  lat  = c( 5.550,   5.667,  5.534,   5.808)
) |>
  st_as_sf(coords = c("lon", "lat"), crs = 4326) |>
  st_transform(crs(built))

# --- 2. Look and feel ----------------------------------------------------------
bg       <- "#0d0d0d"
palette  <- c("#7a3410", "#f0662a", "#ffd479")    # sparse, mixed, dense
status_colour <- c("Near-observed" = "#ffd479",
                   "Interpolated"  = "#f0662a",
                   "Projected"     = "grey60")

bb <- ext(built)    # map extent, used to position the year label in the sea

# --- 3. A function that draws one frame ----------------------------------------
draw_frame <- function(y, path) {
  r  <- built[[paste0("built_", y)]]
  df <- as.data.frame(r, xy = TRUE, na.rm = TRUE)
  names(df)[3] <- "built_m2"
  
  df <- df |>
    mutate(density = cut(built_m2 / 10000, breaks = c(0, 0.1, 0.5, 1),
                         labels = c("Sparse (under 10% of cell)",
                                    "Mixed (10-50%)",
                                    "Dense (over 50%)"))) |>
    filter(!is.na(density))          # cells with no building are left blank
  
  info <- totals |> filter(year == y)
  
  p <- ggplot() +
    geom_tile(data = df, aes(x, y, fill = density), width = 100, height = 100) +
    geom_sf(data = study, fill = NA, colour = "grey22", linewidth = 0.15) +
    geom_sf(data = places, shape = 21, size = 1.6, fill = "grey92", colour = bg, stroke = 0.6) +
    geom_sf_label(data = places, aes(label = name), size = 2.4, fontface = "bold",
                  colour = "grey92", fill = alpha("black", 0.7),
                  label.size = 0, nudge_y = 6000) +
    annotate("text", x = bb$xmax - 6000, y = bb$ymin + 36000, label = y,
             hjust = 1, size = 17, fontface = "bold", colour = "grey92") +
    annotate("text", x = bb$xmax - 6000, y = bb$ymin + 22000, label = info$status,
             hjust = 1, size = 5, fontface = "bold", colour = status_colour[[info$status]]) +
    annotate("text", x = bb$xmax - 6000, y = bb$ymin + 13000,
             label = paste0(format(round(info$built_ha), big.mark = ","), " ha built up"),
             hjust = 1, size = 4, colour = "grey70") +
    scale_fill_manual(values = palette, drop = FALSE) +
    coord_sf(datum = NA) +
    labs(title = "Accra's built-up footprint, 1975 to 2030",
         subtitle = "Only 1975, 1990, 2000, 2015 and 2020 are close to satellite observations",
         fill = NULL,
         caption = "Data: GHS-BUILT-S R2023A (JRC). 2025 and 2030 are model projections.") +
    theme_void() +
    theme(
      plot.background = element_rect(fill = bg, colour = NA),
      plot.title.position = "plot",
      plot.title    = element_text(face = "bold", size = 14, colour = "grey95", margin = margin(b = 3)),
      plot.subtitle = element_text(size = 9.5, colour = "grey65", margin = margin(b = 8)),
      plot.caption  = element_text(size = 7.5, colour = "grey55"),
      plot.margin   = margin(12, 12, 8, 12),
      legend.position = "bottom",
      legend.text   = element_text(size = 9, colour = "grey90"),
      legend.key.size = unit(0.4, "cm")
    )
  
  ggsave(path, p, width = 9, height = 6.8, dpi = 100, bg = bg)
  message("Frame ", y, " saved")
}

# --- 4. Test ONE frame first ------------------------------------------------------
dir.create("data/interim/frames", showWarnings = FALSE, recursive = TRUE)
draw_frame(2020, "data/interim/frames/test_2020.png")
# Open data/interim/frames/test_2020.png and check it before running section 5.

# --- 5. Draw all 12 frames ----------------------------------------------------------
frames <- file.path("data/interim/frames", sprintf("frame_%d.png", years))
walk2(years, frames, draw_frame)

stopifnot(all(file.exists(frames)))

# --- 6. Stitch into a GIF -----------------------------------------------------------
dir.create("maps/animated", showWarnings = FALSE, recursive = TRUE)

frames_with_pause <- c(frames, rep(frames[length(frames)], 3))   # hold the last frame

gifski(frames_with_pause, "maps/animated/accra_sprawl.gif",
       width = 900, height = 680, delay = 0.7, loop = TRUE, progress = FALSE)

message("GIF size: ", round(file.size("maps/animated/accra_sprawl.gif") / 1e6, 1), " MB")

