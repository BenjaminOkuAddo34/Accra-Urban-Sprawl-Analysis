# 03_download_epochs.R
# Download GHS-BUILT-S R2023A (100 m, Mollweide) for every epoch, 1975-2030,
# for the two tiles that cover the study area. Safe to re-run: skips files you have.

library(tidyverse)

options(timeout = 1800)   # up to 30 minutes per file on a slow connection

years <- seq(1975, 2030, by = 5)        # 1975, 1980, ..., 2030
tiles <- c("R9_C18", "R9_C19")

base <- "https://jeodpp.jrc.ec.europa.eu/ftp/jrc-opendata/GHSL/GHS_BUILT_S_GLOBE_R2023A"

# --- 1. One row per file to download --------------------------------------
downloads <- expand_grid(year = years, tile = tiles) |>
  mutate(
    product = paste0("GHS_BUILT_S_E", year, "_GLOBE_R2023A_54009_100"),
    file    = paste0(product, "_V1_0_", tile),
    url     = paste0(base, "/", product, "/V1-0/tiles/", file, ".zip"),
    tif     = file.path("data/raw/ghsl", paste0(file, ".tif"))
  )

downloads |> select(year, tile, tif)    # 24 rows

# --- 2. A function that downloads and unzips one tile --------------------
get_tile <- function(url, tif) {
  if (file.exists(tif)) {
    message("Already have: ", basename(tif))
    return(invisible(TRUE))
  }
  
  zip <- tempfile(fileext = ".zip")
  message("Downloading:  ", basename(url))
  
  ok <- tryCatch({
    download.file(url, zip, mode = "wb", quiet = TRUE)
    TRUE
  }, error = function(e) {
    message("  FAILED: ", conditionMessage(e))
    FALSE
  })
  
  if (ok) {
    inside     <- unzip(zip, list = TRUE)$Name           # what's in the zip?
    tif_inside <- inside[str_detect(inside, "\\.tif$")]  # keep only the .tif
    unzip(zip, files = tif_inside, exdir = "data/raw/ghsl", junkpaths = TRUE)
    unlink(zip)                                          # delete the zip
  }
  invisible(ok)
}

# --- 3. Run it for all 24 files --------------------------------------------
walk2(downloads$url, downloads$tif, get_tile)

# --- 4. Check -------------------------------------------------------------
downloads <- downloads |> mutate(have = file.exists(tif))

downloads |> count(have)                         # expect 24 TRUE
downloads |> filter(!have) |> select(year, tile) # anything missing?

total_mb <- sum(file.size(downloads$tif), na.rm = TRUE) / 1e6
message("Total size of tiles: ", round(total_mb), " MB")

