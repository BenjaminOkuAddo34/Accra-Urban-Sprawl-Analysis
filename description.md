---
title: Accra Urban Sprawl Analysis
aliases: [Accra Sprawl, accra-urban-sprawl-analysis]
tags: [project/portfolio, lang/r, gis, remote-sensing, urban-growth, accra, dataviz]
status: planning
started: 2026-12-10
related: ["[[Accra Urban Heat Island Analysis]]", "[[Ghana Forest Loss Explorer]]", "[[Ghana Population & Socioeconomic Data Analysis]]", "[[UrbanGrowth Intelligence]]"]
---

# Accra Urban Sprawl Analysis

Mapping how Accra's built-up area has spread across Greater Accra and into neighbouring Central and Eastern regions since 1975, using the Global Human Settlement Layer, R and an interactive Quarto site.

> [!abstract] One-line pitch
> Fifty years of Accra outgrowing its boundary, measured by district, direction and distance, and animated in R.

## 1. Overview

**Category:** Remote sensing, urban growth analysis, GIS, data visualisation
**Study area:** Greater Accra Region plus the bordering districts of Central Region (Kasoa, Awutu Senya, Gomoa) and Eastern Region (Akuapem, Nsawam), with exact districts to be confirmed
**Period:** GHSL epochs in 5-year steps from 1975, with modelled epochs labelled separately
**Tools:** R, terra, sf, exactextractr, landscapemetrics, ggplot2, gganimate, leaflet, Quarto, QGIS

### Question

How far and in which direction has Accra's built-up area spread since 1975? Which districts gained the most built-up land? Is new growth filling in close to the centre, or appearing in scattered patches further out?

### What this project will do

- Load the GHSL built-up surface for every epoch and crop it to the study area.
- Measure built-up area per district and per epoch, in hectares and as a share of district land.
- Rank districts by built-up area added, percentage change and annual growth rate.
- Measure growth by distance from central Accra (5 km rings) and along the main corridors west to Kasoa, east to Tema and Ashaiman, and north to Nsawam and the Aburi road.
- Track whether growth is compact or scattered using landscape metrics.
- Publish an animated, interactive Quarto site and static maps.

## 2. Why this project

1. **Learn R** by repeating, in a new language, a workflow I already know in Python (load, clean, summarise by district, map, publish).
2. **Connect my Accra and Ghana work** into one story:
   - [[Accra Urban Heat Island Analysis]] found that Ashaiman, Ablekuma and central Accra were hotter than the city average in all five dry seasons. *Does built-up density explain the heat ranking?*
   - [[Ghana Forest Loss Explorer]] found that peri-urban Greater Accra lost about 40% of its 2000 forest (Adenta about 77%, Ga East about 66%, Kpone Katamanso about 57%). The forest data couldn't confirm urban expansion as the cause. *Did built-up land expand in the same places and years?*
   - [[Ghana Population & Socioeconomic Data Analysis]] has 2021 census populations by district. *How many square metres of built-up land per person, and is that rising or falling?*
3. **Set up [[UrbanGrowth Intelligence]].** This project is the baseline that later Random Forest classification from raw imagery can improve on.

## 3. Planned visuals

Each visual answers one question and comes with a short "so what?" caption.

| # | Visual | Question it answers | R tools |
|---|---|---|---|
| V1 | Animated sprawl map, 1975 to present | What does the spread look like? | `gganimate`, `terra` |
| V2 | Small-multiples map, one panel per epoch | How do the epochs compare side by side? | `ggplot2` `facet_wrap`, `tmap` |
| V3 | "Epoch built" map, with cells coloured by when they first became built-up | When did each area urbanise? | `terra`, `scico` |
| V4 | Before/after swipe map, 1975 vs latest observed epoch | How big is the change? | `leaflet`, `leaflet.extras2` |
| V5 | District bump chart of growth rank by epoch | Which districts lead, and does that change? | `ggbump` |
| V6 | Rose chart of growth by compass direction | Which way is Accra growing? | `ggplot2` + `coord_polar` |
| V7 | Built-up area added by distance ring | How far out is new building appearing? | `ggplot2` |
| V8 | Compactness panel (patch count, patch density, largest patch share) | Is growth compact or scattered? | `landscapemetrics`, `patchwork` |
| V9 | Key-findings cards | What's the takeaway? | Quarto callouts |
| ⭐ | 3D built-up density relief (stretch) | Showcase visual | `rayshader` |

**Style rules:** one palette across all maps, a colour-blind-safe sequential scale for time, modelled epochs hatched or labelled on every visual, and grey for areas whose base is too small to show a percentage. The forest dashboard used the same grey rule.

## 4. Data and methods

### Data

| Dataset | Use |
|---|---|
| GHS-BUILT-S (JRC Global Human Settlement Layer) | Built-up surface per cell for each epoch, the core of the project |
| GHS-POP or WorldPop | Population per epoch, for land use per person |
| 2021 Census district populations (from the population project) | Check the population layers against census totals |
| ESA WorldCover | Independent check of the built-up extent, and land converted (stretch) |
| geoBoundaries ADM1 and ADM2 v6.0.0 | Regions and districts, the same version used in the heat and forest projects |
| OpenStreetMap via `osmdata` | Main roads for corridor analysis |
| Hansen forest loss results (from the forest project) | Overlap of forest loss and new built-up land (stretch) |

> [!warning] Check before starting
> - Confirm the current GHSL release: epochs, resolution, projection, and which epochs are modelled rather than observed.
> - Use geoBoundaries, not GADM via `geodata`. GADM's Ghana file may still show the older 10 regions. Join on `shapeID`, never on names.

### Definitions

- **Built-up surface:** GHSL's estimate of built-up area (m²) within each cell. Area totals are calculated by summing this value, not by counting cells.
- **Built-up cell:** used only for the landscape metrics. A cell counts as built-up if its built-up share is at or above a threshold (default to be chosen, with sensitivity tested at several values, as with the forest canopy threshold).
- **Central Accra:** a fixed point in the Accra CBD, stated in the methods. This is a judgment call.
- **Corridor:** land within a set distance of a main road on each route (a buffer width to be decided and stated).
- **Annual growth rate:** compound rate between two epochs, (end / start)^(1 / years) − 1.

### Planned processing steps

1. **Load boundaries** with `sf`, check the counts and CRS, and select the study districts.
2. **Load GHSL** with `terra`, crop and mask to the study area straight away, and reproject to UTM zone 30N (EPSG:32630).
3. **Stack epochs** into one multi-layer raster.
4. **Summarise by district** with `exactextractr`, giving built-up hectares per district per epoch.
5. **Calculate change:** hectares added, percentage change and annual growth rate for each period.
6. **Build the "epoch built" raster** showing the first epoch in which each cell passes the threshold.
7. **Distance and direction:** distance and bearing from central Accra for every cell, summarised by 5 km ring and compass sector.
8. **Corridors:** buffer the OSM main roads and summarise growth inside and outside each corridor.
9. **Compactness:** binary built-up rasters per epoch, run through `landscapemetrics`.
10. **Publish:** Quarto site with `leaflet` maps on GitHub Pages, plus static maps from `ggplot2` and QGIS.

### Planned validation checks

| Check | Expected result |
|---|---|
| Districts and rows | Every study district has a row for every epoch, none missing |
| District totals vs study-area total | Equal within a small tolerance (document the difference) |
| Built-up exceeding land area | No district shows more built-up area than its land area |
| Decreases between epochs | Count and list any; report rather than hide them |
| GHSL vs ESA WorldCover (closest years) | Similar extent; document where they disagree |
| Threshold sensitivity | Compactness trend direction stable across thresholds, or say it isn't |

### Showing results honestly

- **Modelled epochs** are labelled on every chart and map and are left out of the headline findings.
- **Percentages are hidden where the 1975 base is tiny.** A district with almost no built-up land in 1975 can show a 5,000% increase. Hectares are always shown. The cut-off is a judgment call.
- **Correlation is not cause.** Overlaps with heat or forest loss are reported as overlaps, not proof.

## 5. Planned results tables

| File | Contents |
|---|---|
| `district_builtup_by_epoch.csv` | Built-up hectares per district per epoch, with `shapeID` and region |
| `district_growth_summary.csv` | Hectares added, % change and annual growth rate per period |
| `growth_by_distance_ring.csv` | Built-up hectares added per 5 km ring per period |
| `growth_by_corridor.csv` | Growth inside each corridor buffer vs outside |
| `landscape_metrics_by_epoch.csv` | Patch count, patch density and largest patch share per epoch |
| `threshold_sensitivity.csv` | Metrics at each built-up threshold |

## 6. Anticipated limitations

- **GHSL is a model, not a survey.** It is derived from satellite imagery, and early epochs (1975, 1990) come from older, coarser sensors. They are less reliable than recent ones.
- **Recent epochs may be projections.** These are labelled and kept out of the findings.
- **Built-up is not the same as urban.** Informal, low-density and partly built plots may be undercounted, and roads or bare compounds may be counted.
- **Resolution limits small features.** Single houses and narrow roads may be missed at coarser resolutions.
- **Boundaries are a snapshot.** Districts have been split repeatedly since 1975. All epochs are summarised with today's geoBoundaries districts, so a "district" in 1975 didn't exist as an administrative unit.
- **Distance and corridor results depend on choices.** The centre point, ring width and buffer width are judgment calls and are stated.
- **Thresholds affect compactness.** The metrics depend on the built-up threshold, which is why sensitivity is tested.
- **Causes are not identified.** The data shows where building appeared, not why.

## 7. Learning path

Each stage ends with a visual.

| Stage | R skill | Output |
|---|---|---|
| 1. R basics | RStudio, data frames, `\|>`, `dplyr` (like pandas) | Tidy district table |
| 2. Boundaries | `sf`, geoBoundaries, filtering, `ggplot2` | Study-area map |
| 3. First raster | `terra`: read, crop, mask, reproject | Built-up map for one epoch |
| 4. Many epochs | Raster stacks, `purrr` | V2 small multiples, then V1 animation |
| 5. Change | Raster maths, reclassification | V3 "epoch built" map |
| 6. District stats | `exactextractr`, `group_by`, validation checks | V5 bump chart and results tables |
| 7. Distance and direction | Distance and bearing rasters, buffers | V6 rose chart and V7 rings |
| 8. Compactness | `landscapemetrics`, threshold sensitivity | V8 panel |
| 9. Publish | Quarto, `leaflet`, GitHub Pages | V4 swipe map and live site |

**Python to R translations to note as I go:** GeoPandas → `sf`, Rasterio → `terra`, `rasterstats`/`zonal_stats` → `exactextractr`, matplotlib/seaborn → `ggplot2`, Folium → `leaflet`, notebooks → Quarto, `requirements.txt` → `renv.lock`.

## 8. Project status

| Item | Status |
|---|---|
| Project definition | Complete |
| Repository structure and first commit | Next |
| Boundaries and study area | Planned |
| GHSL download, crop and stack | Planned |
| District statistics and validation | Planned |
| Distance, corridor and compactness analysis | Planned |
| Visuals V1 to V9 | Planned |
| Quarto site on GitHub Pages | Planned |
| README and limitations | Planned |

## 9. Data credits and license

- Built-up surface and population: European Commission Joint Research Centre, Global Human Settlement Layer (cite the exact release used).
- Boundaries: geoBoundaries v6.0.0 (CC BY 4.0).
- Land cover: ESA WorldCover (CC BY 4.0).
- Roads: © OpenStreetMap contributors (ODbL).
- **License:** MIT. External datasets keep their own licenses.
- **Author:** Benjamin Oku Addo

## Log
- 2026-12-10: Project defined and refined against the heat, forest and population READMEs. Next: folder structure and first Git commit.