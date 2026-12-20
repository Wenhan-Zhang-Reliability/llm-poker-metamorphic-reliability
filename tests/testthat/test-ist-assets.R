test_that("IST triangulation uses the matched 120 states and exact paired contrasts", {
  setwd(project_root)
  ids <- ist_sensitivity_ids()
  expect_equal(length(ids), 120L)
  expect_equal(anyDuplicated(ids), 0L)
  tri <- read.csv("data/derived/revision/cross_occasion_drift_triangulation.csv", stringsAsFactors = FALSE)
  contrasts <- read.csv("data/derived/revision/cross_occasion_drift_contrasts.csv", stringsAsFactors = FALSE)
  expect_equal(nrow(tri), 255L)
  expect_equal(nrow(contrasts), 105L)
  expect_true(all(contrasts$n_states == 120L))
  expect_true(all(contrasts$n_boot == 10000L))
  sol <- contrasts[contrasts$model_id == "gpt-6-sol" & contrasts$metric == "mr_all_case", ]
  drift <- sol$estimate[sol$comparison == "dec_blind_2b_minus_oct_blind"]
  same_day <- sol$estimate[sol$comparison == "strict_minus_dec_blind_2b"]
  naive <- sol$estimate[sol$comparison == "strict_minus_oct_blind"]
  expect_equal(drift, -0.0625)
  expect_equal(same_day, -0.0104166666666667, tolerance = 1e-12)
  expect_equal(naive, drift + same_day, tolerance = 1e-12)
})

test_that("IST deferred telemetry captures cached-prompt and reasoning shifts", {
  telemetry <- read.csv(file.path(project_root, "data/derived/revision/deferred_cohort_telemetry_drift.csv"),
                        stringsAsFactors = FALSE)
  expect_equal(nrow(telemetry), 55L)
  expect_setequal(unique(telemetry$model_id), ist_deferred_models())
  luna <- telemetry[telemetry$model_id == "gpt-6-luna" & telemetry$metric == "cached_tokens_mean", ]
  kimi <- telemetry[telemetry$model_id == "kimi-for-coding" & telemetry$metric == "reasoning_median", ]
  expect_equal(luna$difference, 3511.49860956618, tolerance = 1e-8)
  expect_equal(kimi$oct_blind, 496)
  expect_equal(kimi$dec_strict, 204)
  expect_equal(kimi$difference, -292)
})

test_that("IST manifest verifies every recursive revision CSV", {
  setwd(project_root)
  manifest <- ist_update_manifest()
  for (i in seq_len(nrow(manifest))) {
    path <- file.path("data/derived/revision", manifest$file[i])
    expect_true(file.exists(path))
    expect_equal(nrow(read.csv(path)), manifest$rows[i])
    expect_equal(digest::digest(path, algo = "sha256", file = TRUE), manifest$sha256[i])
  }
})
