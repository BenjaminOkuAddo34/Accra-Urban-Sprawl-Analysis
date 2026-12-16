# 11_key_findings.R
# Build the headline numbers and sentences from the saved result tables.
# Nothing is typed by hand: every number comes from a CSV written by an earlier script.

library(tidyverse)

# --- 1. Read the tables saved by scripts 04-09 --------------------------------
tot  <- read_csv("reports/builtup_total_by_epoch.csv",      show_col_types = FALSE)
dist <- read_csv("reports/district_growth_1975_2020.csv",   show_col_types = FALSE)
band <- read_csv("reports/builtup_by_distance_band.csv",    show_col_types = FALSE)
sect <- read_csv("reports/builtup_by_sector.csv",           show_col_types = FALSE)
road <- read_csv("reports/growth_near_roads.csv",           show_col_types = FALSE)
lsm  <- read_csv("reports/landscape_metrics_by_epoch.csv",  show_col_types = FALSE)

fmt <- \(x) format(round(x), big.mark = ",")

# --- 2. Finding 1: overall growth -----------------------------------------------
ha_1975  <- tot$built_ha[tot$year == 1975]
ha_2020  <- tot$built_ha[tot$year == 2020]
multiple <- ha_2020 / ha_1975
annual   <- 100 * (multiple^(1 / 45) - 1)

# --- 3. Finding 2: how concentrated is growth across districts? ----------------
dist       <- dist |> arrange(desc(added_ha))
top5_share <- 100 * sum(dist$added_ha[1:5]) / sum(dist$added_ha)

# --- 4. Finding 3: how far out? --------------------------------------------------
added_band <- band |>
  filter(year %in% c(1975, 2020)) |>
  select(band_km, year, built_ha) |>
  pivot_wider(names_from = year, values_from = built_ha, names_prefix = "y") |>
  mutate(added = y2020 - y1975)

beyond20 <- 100 * sum(added_band$added[added_band$band_km >= 20]) / sum(added_band$added)

# Distance at which less than 10% of the land is built up (linear interpolation
# between the two 5 km bands either side of the 10% line). Bands 0-55 km only.
edge_km <- function(yr, threshold = 0.10) {
  d <- band |> filter(year == yr, band_km <= 55) |> arrange(band_km)
  i <- which(d$share_built < threshold)[1]
  stopifnot(!is.na(i), i > 1)
  x0 <- d$band_km[i - 1] + 2.5;  x1 <- d$band_km[i] + 2.5     # band midpoints
  y0 <- d$share_built[i - 1];    y1 <- d$share_built[i]
  x0 + (y0 - threshold) / (y0 - y1) * (x1 - x0)
}
edge_1975 <- edge_km(1975)
edge_2020 <- edge_km(2020)

# --- 5. Finding 4: which direction? -----------------------------------------------
dir_name <- c(N = "north", NE = "north-east", E = "east", SE = "south-east",
              S = "south", SW = "south-west", W = "west", NW = "north-west")

sec <- sect |>
  filter(year %in% c(1975, 2020)) |>
  select(sector, year, built_ha) |>
  pivot_wider(names_from = year, values_from = built_ha, names_prefix = "y") |>
  mutate(added_ha = y2020 - y1975,
         multiple = y2020 / y1975,
         share_of_growth = 100 * added_ha / sum(added_ha)) |>
  arrange(desc(added_ha))

top_sector <- sec[1, ]

# --- 6. Finding 5: near main roads? -------------------------------------------------
r1 <- road |> filter(buffer_km == 1)

# --- 7. Finding 6: compact or scattered? ---------------------------------------------
lsm_change <- lsm |>
  filter(year %in% c(1975, 2020)) |>
  select(year, t, np, ed, lpi) |>
  pivot_longer(c(np, ed, lpi), names_to = "metric", values_to = "value") |>
  pivot_wider(names_from = year, values_from = value, names_prefix = "y") |>
  mutate(ratio = y2020 / y1975)

# The sentence below says "at all four thresholds", so the script must prove it
rises_everywhere <- lsm_change |>
  filter(metric %in% c("np", "ed")) |>
  summarise(ok = all(ratio > 1)) |> pull(ok)
stopifnot(rises_everywhere, n_distinct(lsm$t) == 4)

main <- lsm_change |> filter(abs(t - 0.10) < 1e-9)
np   <- main |> filter(metric == "np")
ed   <- main |> filter(metric == "ed")
lpi  <- main |> filter(metric == "lpi")

# --- 8. Write the sentences ----------------------------------------------------------------
# --- 8. Write the sentences ----------------------------------------------------------------
headlines <- c(
  sprintf("%.1fx", multiple),
  sprintf("%.0f%%", top5_share),
  sprintf("%.0f%%", beyond20),
  sprintf("%.1fx", top_sector$multiple),
  sprintf("%.1fx", r1$growth / r1$land),
  sprintf("+%.0f%%", 100 * (np$ratio - 1))
)

texts <- c(
  # 1. growth
  sprintf("Built-up land grew %.1f-fold between 1975 and 2020, from %s ha to %s ha (about %.1f%% a year).",
          multiple, fmt(ha_1975), fmt(ha_2020), annual),
  
  # 2. concentration
  sprintf("The five districts that added the most land account for %.0f%% of all growth. %s and %s lead, adding about %s and %s ha.",
          top5_share, dist$district[1], dist$district[2],
          fmt(dist$added_ha[1]), fmt(dist$added_ha[2])),
  
  # 3. distance
  sprintf("%.0f%% of new built-up land lies more than 20 km from central Accra. The distance at which built-up land falls below 10%% of the land moved outward from about %.0f km in 1975 to about %.0f km in 2020.",
          beyond20, edge_1975, edge_2020),
  
  # 4. direction
  sprintf("Growth went in several directions at once, but fastest to the %s: that sector added %s ha (%.0f%% of all growth) and grew %.1f-fold.",
          dir_name[[top_sector$sector]], fmt(top_sector$added_ha),
          top_sector$share_of_growth, top_sector$multiple),
  
  # 5. roads
  sprintf("Land within 1 km of a main road makes up %.0f%% of the study area but received %.0f%% of new building. New building was nonetheless less road-hugging than the 1975 city, of which %.0f%% lay within 1 km.",
          100 * r1$land, 100 * r1$growth, 100 * r1$built_1975),
  
  # 6. compactness
  sprintf("At the 10%% threshold, the number of separate built-up patches rose by %.0f%% and edge length per hectare by %.0f%% between 1975 and 2020, and both rose at all four thresholds tested. The largest connected patch grew from %.1f%% to %.1f%% of the study area.",
          100 * (np$ratio - 1), 100 * (ed$ratio - 1), lpi$y1975, lpi$y2020)
)

ids <- c("growth", "concentration", "distance", "direction", "roads", "compactness")

# Guard: all three lists must have the same length, in the same order
stopifnot(length(ids) == length(headlines), length(ids) == length(texts))

findings <- tibble(id = ids, headline = headlines, text = texts)

for (i in seq_len(nrow(findings))) {
  cat("\n", findings$headline[i], "  ", findings$text[i], "\n", sep = "")
}

# --- 9. Save ------------------------------------------------------------------------------------
write_csv(findings, "reports/key_findings.csv")
message("\nSaved reports/key_findings.csv")

