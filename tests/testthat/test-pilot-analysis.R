test_that("pilot summary aggregates agreement, parse and legality rates", {
  results <- data.frame(
    state_id = c("s1", "s1", "s1", "s1"),
    model_id = rep.int("m", 4),
    representation = rep.int("original", 4),
    parse_status = c("ok", "no_match", "ambiguous", "ok"),
    label_agreement = c(TRUE, NA, NA, TRUE),
    mr_consistent = c(TRUE, NA, NA, FALSE),
    legal = c(TRUE, NA, NA, FALSE),
    stringsAsFactors = FALSE
  )
  summary <- summarize_pilot_results(results)
  expect_equal(nrow(summary), 1)
  expect_equal(summary$n, 4L)
  expect_equal(summary$n_states, 1L)
  expect_equal(summary$label_agreement, 1)
  expect_equal(summary$mr_consistent, 0.5)
  expect_equal(summary$parse_failure_rate, 0.5)
  expect_equal(summary$illegal_rate, 0.25)
})

test_that("pilot summary returns every model and representation group", {
  grid <- expand.grid(
    state_id = c("s1", "s2"),
    model_id = c("m1", "m2"),
    representation = c("original", "suits"),
    repeat_index = 1:2,
    stringsAsFactors = FALSE
  )
  grid$parse_status <- "ok"
  grid$legal <- TRUE
  grid$label_agreement <- grid$model_id == "m1"
  grid$mr_consistent <- TRUE
  summary <- summarize_pilot_results(grid)
  expect_equal(nrow(summary), 4)
  expect_equal(summary$label_agreement[summary$model_id == "m1"], c(1, 1))
  expect_equal(summary$label_agreement[summary$model_id == "m2"], c(0, 0))
  expect_equal(summary$representation, c("original", "suits", "original", "suits"))
})

test_that("cluster bootstrap aggregates over states and reports bounds", {
  grid <- expand.grid(
    state_id = c("s1", "s2", "s3", "s4"),
    model_id = c("m1", "m2"),
    representation = c("original", "suits"),
    repeat_index = 1:2,
    stringsAsFactors = FALSE
  )
  grid$label_agreement <- ifelse(
    grid$model_id == "m1", TRUE,
    grid$state_id %in% c("s1", "s2")
  )
  boot <- cluster_bootstrap_pilot(grid, n_boot = 100, seed = 5)
  expect_equal(nrow(boot), 4)
  expect_equal(boot$n_states, rep.int(4L, 4))
  expect_equal(boot$estimate[boot$model_id == "m1"], c(1, 1))
  expect_equal(boot$ci_lower[boot$model_id == "m1"], c(1, 1))
  expect_equal(boot$ci_upper[boot$model_id == "m1"], c(1, 1))
  expect_equal(boot$estimate[boot$model_id == "m2"], c(0.5, 0.5))
  expect_true(all(boot$ci_lower >= 0 & boot$ci_upper <= 1))
  expect_true(all(boot$bootstrap_se >= 0))
})

test_that("bootstrap resamples whole states rather than individual rows", {
  results <- data.frame(
    state_id = c(rep.int("s1", 4), rep.int("s2", 4)),
    model_id = "m",
    representation = "original",
    label_agreement = c(1, 1, 1, 1, 0, 0, 0, 0)
  )
  boot <- cluster_bootstrap_pilot(results, n_boot = 200, seed = 9)
  expect_equal(boot$estimate, 0.5)
  expect_equal(boot$n_states, 2L)
  expect_true(boot$ci_lower %in% c(0, 0.5))
  expect_true(boot$ci_upper %in% c(0.5, 1))
})

test_that("bootstrap supports all-case MR without dropping invalid pairs", {
  results <- data.frame(
    state_id = c("s1", "s1", "s2", "s2"), model_id = "m1",
    representation = rep(c("suits", "chips"), 2),
    mr_all_case = c(1, 0, 0, NA), stringsAsFactors = FALSE
  )
  boot <- cluster_bootstrap_pilot(results, metric = "mr_all_case", group_vars = "model_id",
                                  n_boot = 50, seed = 2)
  expect_equal(boot$estimate, 1 / 3)
  expect_equal(boot$n_rows, 3)
})
