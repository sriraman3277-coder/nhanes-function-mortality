# Run from the project root: Rscript tests/testthat.R
library(testthat)
source("R/functions.R")
test_dir("tests/testthat", env = globalenv(), stop_on_failure = TRUE)
