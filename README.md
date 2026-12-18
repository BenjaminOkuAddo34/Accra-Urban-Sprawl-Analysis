# Accra Urban Sprawl Analysis

How built-up land spread across Greater Accra and its neighbouring districts between 1975 and 2020, measured with R and the Global Human Settlement Layer.

**[View the interactive page](https://benjaminokuaddo34.github.io/Accra-Urban-Sprawl-Analysis/)**

![Built-up land in the study area, 1975 to 2030](maps/animated/accra_sprawl.gif)

*Only 1975, 1990, 2000, 2015 and 2020 are close to satellite observations. The years between are interpolated and 2025-2030 are model projections.*

## Contents

1. [Overview](#1-overview)
2. [Key findings](#2-key-findings)
3. [Maps and charts](#3-maps-and-charts)
4. [Data and methods](#4-data-and-methods)
5. [Results tables](#5-results-tables)
6. [Limitations](#6-limitations)
7. [Repository structure](#7-repository-structure)
8. [How to reproduce](#8-how-to-reproduce)
9. [Project status](#9-project-status)
10. [Data credits and license](#10-data-credits-and-license)

## 1. Overview

**Category:** Remote sensing, urban growth analysis, GIS, data visualisation
**Study area:** 42 districts: all of Greater Accra, plus Central and Eastern region districts within 60 km of central Accra
**Period:** 1975 to 2020 (five near-observed epochs), with interpolated and projected years shown separately
**Tools:** R, terra, sf, exactextractr, landscapemetrics, ggplot2, osmdata, Quarto

### Question

How has Accra's built-up footprint expanded since 1975? Which districts grew most, how far from the centre and in which direction, does the growth follow main roads, and is it becoming more compact or more scattered?

### What this project does

- Downloads the GHS-BUILT-S built-up surface for every epoch and crops it to the study area.
- Totals built-up area by district, by distance and direction from central Accra, and by distance to main roads.
- Measures the shape of the built-up land with landscape metrics at four definitions of "built up".
- Publishes the results as an animated map, static maps, charts and a web page.

This is a learning project in R. It repeats a workflow from my earlier Python projects ([Accra Urban Heat Island Analysis](https://github.com/BenjaminOkuAddo34/Accra-Urban-Heat-Island-Analysis), [Ghana Forest Loss Explorer](https://github.com/BenjaminOkuAddo34/ghana-forest-loss-explorer)) and uses ready-made built-up layers, so the work is change analysis and spatial statistics and not image classification.

## 2. Key findings

These sentences are generated from the result tables by `analysis/11_key_findings.R` and saved in [`reports/key_findings.csv`](reports/key_findings.csv).

- **Built-up land grew 2.3-fold** between 1975 and 2020, from 20,562 ha to 47,837 ha (about 1.9% a year).
- **Growth is concentrated.** The five districts that added the most land account for 45% of all growth. Kpone Katamanso and Weija Gbawe Municipal lead, adding about 2,735 and 2,689 ha.
- **New building is far from the centre.** 77% of new built-up land lies more than 20 km from central Accra. The distance at which built-up land falls below 10% of the land moved outward from about 19 km in 1975 to about 30 km in 2020.
- **Growth went in several directions at once, fastest to the west.** That sector added 7,658 ha (28% of all growth) and grew 4.1-fold.
- **Main roads matter, but less than before.** Land within 1 km of a main road makes up 18% of the study area but received 38% of new building. New building was nonetheless less road-hugging than the 1975 city, of which 50% lay within 1 km.
- **Compact and scattered at once.** At the 10% threshold, the number of separate built-up patches rose by 57% and edge length per hectare by 149%, and both rose at all four thresholds tested. The largest connected patch grew from 4.5% to 10.6% of the study area.

These are associations in modelled data, not causes. See [Limitations](#6-limitations).

## 3. Maps and charts

| Figure | What it shows |
|---|---|
| ![Totals](maps/static/builtup_total_by_epoch.png) | Total built-up area by epoch |
| ![Small multiples](maps/static/builtup_small_multiples_light.png) | The footprint at the five near-observed epochs |
| ![Districts](maps/static/district_growth_1975_2020.png) | Built-up land added by district (top 15) |
| ![Distance](maps/static/growth_by_distance.png) | Share built up and land added, by distance from the centre |
| ![Direction](maps/static/growth_by_direction.png) | Land added by compass direction |
| ![Roads](maps/static/growth_near_roads.png) | Land, buildings and growth near main roads |
| ![Compactness](maps/static/compactness_metrics.png) | Landscape metrics at four thresholds |

A dark version of the small-multiples map is in [`maps/static/`](maps/static/).

## 4. Data and methods

| Dataset | Use |
|---|---|
| GHS-BUILT-S R2023A (JRC), 100 m, 1975-2030 | Built-up surface per cell, in m² |
| geoBoundaries ADM1 and ADM2 | Regions and districts |
| OpenStreetMap (via `osmdata`) | Motorway, trunk and primary roads |

**Workflow.** The two satellite tiles covering the area were downloaded for each of the 12 epochs, cropped to the study districts and stacked into one 12-layer raster. Area totals were summed in an equal-area projection (World Mollweide). Distances and road buffers were measured in UTM zone 30N. Patches were identified with 8-neighbour connectivity.

**Choices that affect the results:** the 60 km study-area reach, the fixed centre point, 5 km distance bands, 45-degree direction sectors, the 5/10/25/50% built-up thresholds, a 5 ha "small patch" cut-off, percentages hidden below 50 ha, and road buffers of 1, 2 and 5 km. All are listed in the [web page](https://benjaminokuaddo34.github.io/accra-urban-sprawl-analysis/#data-and-method).

**Checks:** cell values stay within the physical limit of 10,000 m²; district totals match whole-raster totals within 0.2% for every epoch; distance-band totals add back up; and landscape-metric areas match an independent cell count. These show the processing is consistent, not that the satellite estimates are accurate.

## 5. Results tables

All tables are in [`reports/`](reports/).

| File | Contents |
|---|---|
| [`builtup_total_by_epoch.csv`](reports/builtup_total_by_epoch.csv) | Study-area built-up hectares per epoch, with each epoch's reliability |
| [`district_builtup_by_epoch.csv`](reports/district_builtup_by_epoch.csv) | Built-up hectares for each district and epoch (42 districts × 12 epochs) |
| [`district_growth_1975_2020.csv`](reports/district_growth_1975_2020.csv) | Growth per district, with rank and share built in 2020 |
| [`builtup_by_distance_band.csv`](reports/builtup_by_distance_band.csv) | Built-up land by 5 km distance band |
| [`builtup_by_sector.csv`](reports/builtup_by_sector.csv) | Built-up land by compass sector |
| [`growth_near_roads.csv`](reports/growth_near_roads.csv) | Shares of land, buildings and growth near main roads |
| [`landscape_metrics_by_epoch.csv`](reports/landscape_metrics_by_epoch.csv) | Patch metrics by epoch and threshold |
| [`key_findings.csv`](reports/key_findings.csv) | The headline numbers and sentences |

Notes on using them:

- Join districts on `shapeID`, not on names.
- In the distance and sector tables, `land_ha` is a count of 100 m cells, so it differs slightly from polygon area along district borders.
- In the landscape-metrics table, `ca` is the **footprint** (cells that pass the threshold, counted as whole hectares), not the built-up area.
- Percentage change is left empty for districts with under 50 ha built up in 1975.

## 6. Limitations

- **The layers are model estimates, not surveys.** Only five epochs are close to observations. The rest are interpolated or projected.
- **The satellite source changes over time** (older Landsat before 2018, Sentinel-2 after), which may affect the slower growth after 2015 and some landscape metrics.
- **It measures building cover, not urban land or population.** Even the densest districts top out at about half to three fifths of their land. It does not show why growth happened.
- **The study area and centre point are choices.** Accra has more than one centre (Tema was already a node in 1975), and Koforidua is a separate growing city.
- **District boundaries are a snapshot.** Every epoch is summarised with today's districts.
- **Close district ranks are ties**, and percentages from tiny starting points mislead.
- **Roads show association, not cause.** The road network is today's, and only main roads are included.
- **Compactness depends on the definition of "built up".** Only the direction of two results holds at every threshold.
- **No ground-truth validation.** All checks are internal.

The full discussion is on the [web page](https://benjaminokuaddo34.github.io/accra-urban-sprawl-analysis/#limitations).

## 7. Repository structure

```text
accra-urban-sprawl-analysis/
│
├── analysis/                  # R scripts, numbered
│   ├── 01_study_area.R
│   ├── 02_first_raster.R
│   ├── 03_download_epochs.R
│   ├── 04_stack_epochs.R
│   ├── 05_district_stats.R
│   ├── 06_small_multiples.R
│   ├── 07_distance_direction.R
│   ├── 08_road_corridors.R
│   ├── 09_compactness.R
│   ├── 10_animation.R
│   └── 11_key_findings.R
│
├── data/                      # Not tracked by Git (downloaded or generated)
│   ├── raw/                   #   boundaries, GHSL tiles, OSM roads
│   ├── interim/               #   cropped rasters
│   └── processed/             #   study districts
│
├── maps/
│   ├── static/                # PNG maps and charts
│   └── animated/              # accra_sprawl.gif
│
├── reports/                   # Result tables (CSV)
├── docs/                      # The rendered web page (GitHub Pages)
│
├── _quarto.yml
├── index.qmd                  # Source of the web page
├── styles.css
├── LICENSE
└── README.md
```

## 8. How to reproduce

1. **Install R, RStudio and [Quarto](https://quarto.org).**
2. **Clone the repository** and open `accra-urban-sprawl-analysis.Rproj` in RStudio.
3. **Install the packages:**

   ```r
   install.packages(c("tidyverse", "sf", "terra", "exactextractr",
                      "landscapemetrics", "osmdata", "patchwork",
                      "gifski", "knitr", "rmarkdown"))
   ```

4. **Run the scripts in `analysis/` in this order:** `01`, `03`, `02`, `04`, `05`, `06`, `07`, `08`, `09`, `10`, `11`. Script 03 downloads the satellite tiles, so it runs before 02, and script 04 compares its 2020 total with the one saved by 02. Scripts 01, 03 and 08 download their data on the first run and skip anything already downloaded.
5. **Render the page:** `quarto render` in the Terminal, or `quarto preview` to view it while editing.

The satellite tiles are a few hundred MB in total. The `data/` folder is not stored in the repository.

## 9. Project status

| Item | Status |
|---|---|
| Study area and boundaries | Complete |
| Built-up maps for every epoch, 1975-2030 | Complete |
| District statistics and growth ranking | Complete |
| Distance, direction and road analysis | Complete |
| Compact vs scattered (landscape metrics) | Complete |
| Animated map and web page | Complete |
| Population vs built-up growth | Not started |
| Land converted (farmland, forest, wetland) | Not started |
| Growth projection to 2030 per district | Not started |
| Overlay with the heat and forest projects | Not started |

## 10. Data credits and license

**Data**

- Built-up surface: Pesaresi, M. and Politis, P. (2023), GHS-BUILT-S R2023A, European Commission, Joint Research Centre (CC BY 4.0).
- District boundaries: geoBoundaries (CC BY 4.0).
- Roads: © OpenStreetMap contributors (ODbL).

**Software:** R, sf, terra, exactextractr, landscapemetrics, osmdata, ggplot2, Quarto.

**License:** this project is published under the MIT License (see [`LICENSE`](LICENSE)). External datasets keep their own licenses.

**Author:** Benjamin Oku Addo