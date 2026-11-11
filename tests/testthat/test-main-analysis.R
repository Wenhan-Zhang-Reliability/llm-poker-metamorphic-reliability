make_main_analysis_results <- function() {
  data.frame(
    request_id = paste0("r", 1:6), state_id = "s1", model_id = "m1",
    prompt_family = "pokerbench-native", representation = rep(c("original", "suits", "chips"), each = 2),
    repeat_index = rep(c(1, 2), 3), parse_status = c("ok", "ok", "ok", "no_match", "ok", "ok"),
    parsed_action = c("fold", "fold", "fold", NA, "raise 4", "raise 4"),
    expected_label = "fold", label_agreement = c(TRUE, TRUE, TRUE, FALSE, FALSE, FALSE),
    mr_consistent = c(TRUE, TRUE, TRUE, NA, FALSE, FALSE), output_relation = c("identity", "identity", "identity", "identity", "chips", "chips"),
    scale_factor = c(1, 1, 1, 1, 2, 2), phase = "preflop", evaluation_at = "Preflop",
    stringsAsFactors = FALSE
  )
}

test_that("all-case MR counts invalid transformed output as failure", {
  results <- add_main_reliability_metrics(make_main_analysis_results())
  expect_equal(results$mr_all_case[results$representation == "suits"], c(1, 0))
  expect_equal(results$mr_all_case[results$representation == "chips"], c(0, 0))
  expect_true(all(is.na(results$mr_all_case[results$representation == "original"])))
  expect_true(is.na(results$label_agreement_conditional[4]))
})

test_that("repeat agreement has all-case and conditional definitions", {
  repeats <- main_repeat_agreement(make_main_analysis_results())
  expect_equal(nrow(repeats), 3L)
  expect_setequal(repeats$representation, c("original", "suits", "chips"))
  expect_equal(repeats$repeat_all_case[match(c("original", "suits", "chips"), repeats$representation)], c(1, 0, 1))
  expect_equal(repeats$repeat_conditional[match(c("original", "suits", "chips"), repeats$representation)], c(1, NA, 1))
})

test_that("metric summary preserves missing conditional MR", {
  summary <- main_metric_summary(make_main_analysis_results())
  expect_equal(summary$mr_all_case[summary$representation == "suits"], 0.5)
  expect_equal(summary$mr_conditional[summary$representation == "suits"], 1)
  expect_true(is.na(summary$mr_all_case[summary$representation == "original"]))
  pooled <- main_metric_summary(make_main_analysis_results(), group_vars = "model_id")
  expect_equal(pooled$mr_all_case, 0.25)
  expect_equal(pooled$mr_conditional, 1 / 3)
})

test_that("paired cluster bootstrap compares matched transformed observations", {
  first <- make_main_analysis_results()
  second <- first
  second$model_id <- "m2"
  second$request_id <- paste0(second$request_id, "-m2")
  second$mr_consistent <- TRUE
  results <- rbind(first, second)
  paired <- main_paired_data(results, "mr_all_case", "m1", "m2", c("suits", "chips"))
  expect_equal(nrow(paired), 4L)
  expect_equal(mean(paired$delta), -0.75)
  contrast <- paired_cluster_bootstrap(results, "mr_all_case", "m1", "m2",
                                       c("suits", "chips"), n_boot = 20, seed = 1)
  expect_equal(contrast$estimate, -0.75)
  expect_equal(contrast$n_states, 1)
  expect_equal(contrast$n_boot, 20)
})

test_that("family contrasts use the official DeepSeek Pro id", {
  first <- make_main_analysis_results()
  first$model_id <- "deepseek-flash"
  second <- make_main_analysis_results()
  second$model_id <- "deepseek-v4-pro"
  second$request_id <- paste0(second$request_id, "-pro")
  second$mr_consistent <- TRUE
  contrasts <- main_family_contrasts(rbind(first, second), n_boot = 10, seed = 1)
  expect_equal(nrow(contrasts), 1L)
  expect_equal(contrasts$model_a, "deepseek-flash")
  expect_equal(contrasts$model_b, "deepseek-v4-pro")
  expect_true("p_holm" %in% names(contrasts))
})
