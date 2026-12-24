person <- function(...) {
  base <- as.list(setNames(rep(1, 10), c("PFQ054", paste0("PFQ061", c("A", "B", "C", "F", "G", "H", "J", "K", "L")))))
  base$PFQ054 <- 2
  as.data.frame(modifyList(base, list(...)))
}
level <- function(...) as.character(function_level(person(...)))

test_that("the most severe limitation wins", {
  expect_equal(level(), "No limitation")
  expect_equal(level(PFQ061B = 2), "Mobility only")
  expect_equal(level(PFQ061B = 2, PFQ061F = 3), "Household tasks")
  expect_equal(level(PFQ061B = 2, PFQ061F = 3, PFQ061L = 4), "Self-care")
})

test_that("people who use walking equipment are never counted as having no limitation", {
  expect_equal(level(PFQ054 = 1, PFQ061B = NA_real_, PFQ061C = NA_real_), "Mobility only")
})

test_that("'do not do this activity', refused and don't know are not difficulty by default", {
  for (code in c(5, 7, 9)) expect_equal(level(PFQ061G = code), "No limitation")
  expect_equal(as.character(function_level(person(PFQ061G = 5), count_not_done = TRUE)), "Household tasks")
})

test_that("mortality file is read from the right columns", {
  f <- tempfile()
  #            123456        15,16                          43-45 46-48
  writeLines(c("021005        10   ..                     201201", "021006        11001001                    045044",
               "021007        2.   ..                     .  .  "), f)
  m <- read_mortality(f)
  expect_equal(m$SEQN, c(21005, 21006, 21007))
  expect_equal(m$eligible, c(1, 1, 2))
  expect_equal(m$died, c(0, 1, NA))
  expect_equal(m$months[1], 201)
  expect_true(is.na(m$months[3]))
})

test_that("weights are divided by the number of pooled cycles", {
  d <- cbind(person(), data.frame(
    WTINT2YR = 8000, RIDAGEYR = 85, RIAGENDR = 2, RIDRETH1 = 3, DMDEDUC2 = 3, INDFMPIR = NA, SMQ020 = 1, SMQ040 = 3,
    DIQ010 = 2, BPQ020 = 1, MCQ160B = 2, MCQ160C = 2, MCQ160E = 2, MCQ160F = 9, MCQ160G = 2, MCQ160K = 2, MCQ220 = 2,
    eligible = 1, died = 0, months = 60))
  v <- add_variables(d)
  expect_equal(v$weight, 1000)
  expect_equal(v$age, 80)
  expect_equal(v$age_80plus, 1)
  expect_equal(as.character(v$smoking), "Former")
  expect_equal(as.character(v$income), "Unknown")
  expect_equal(v$stroke, 0)
  expect_true(v$in_study)
})
