# Download NHANES 2003-2018 questionnaire files and the linked mortality files (public use).
# Usage: Rscript R/download.R
source("R/functions.R")
options(timeout = 600)
dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)

fetch <- function(url) {
  dest <- file.path("data/raw", basename(url))
  if (!file.exists(dest)) download.file(url, dest, mode = "wb", quiet = TRUE)
}
for (i in seq_len(nrow(cycles))) {
  y <- cycles$year[i]
  for (f in components) {
    fetch(sprintf("https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/%d/DataFiles/%s_%s.xpt", y, f, cycles$suffix[i]))
  }
  fetch(sprintf(paste0("https://ftp.cdc.gov/pub/Health_Statistics/NCHS/datalinkage/linked_mortality/",
                       "NHANES_%d_%d_MORT_2019_PUBLIC.dat"), y, y + 1))
  message("Cycle ", y, "-", y + 1, " ready")
}
