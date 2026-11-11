make_main_analysis_results <- function() {
  data.frame(
    request_id = paste0("r", 1:6), state_id = "s1", model_id = "m1",
    prompt_family = "pokerbench-native", representation = rep(c("original", "suits", "chips"), each = 2),
    repeat_index = rep(c(1, 2), 3), parse_status = c("ok", "ok", "ok", "no_match", "ok", "ok"),
    parsed_action = c("fold", "fold", "fold", NA, "raise 4", "raise 4"),
    expected_label = "fold", label_agreement = c(TRUE, TRUE, TRUE, FALSE, FALSE, FALSE),
    mr_consistent = c(TRUE, TRUE, TRUE, NA, FALSE, FALSE),
    output_relation = rep(c("identity", "identity", "chips"), each = 2),
    scale_factor = rep(c(1, 1, 2), each = 2), phase = "preflop", evaluation_at = "Preflop",
    stringsAsFactors = FALSE
  )
}

test_that("MR is compared with the original repeat baseline", {
  results <- make_main_analysis_results()
  rows <- main_mr_repeat_baseline_rows(results)
  expect_equal(rows$repeat_all_case, c(1, 1, 1, 1))
  expect_equal(rows$repeat_conditional, c(1, 1, 1, 1))
  expect_equal(rows$delta_all, c(0, -1, -1, -1))
  contrast <- main_mr_repeat_contrasts(results, n_boot = 20L, seed = 1L)
  expect_equal(contrast$estimate, -0.75)
  expect_equal(contrast$n_rows, 4L)
})

test_that("stratified bootstrap accepts evaluation strata", {
  results <- make_main_analysis_results()
  out <- cluster_bootstrap_pilot(results, n_boot = 10L, metric = "label_agreement",
                                 group_vars = "model_id", strata_var = "evaluation_at")
  expect_equal(out$estimate, 0.5)
  expect_equal(out$n_boot, 10L)
})

test_that("repeat summaries keep all-case and conditional denominators separate", {
  results <- make_main_analysis_results()
  second_state <- results[results$representation == "original", , drop = FALSE]
  second_state$state_id <- "s2"
  second_state$request_id <- paste0(second_state$request_id, "-s2")
  second_state$parse_status[2L] <- "no_match"
  second_state$parsed_action[2L] <- NA_character_
  results <- rbind(results, second_state)
  summary <- main_original_repeat_summary(results)
  expect_equal(summary$n_pairs, 2L)
  expect_equal(summary$n_valid_pairs, 1L)
  expect_equal(summary$repeat_all_case, 0.5)
  expect_equal(summary$repeat_conditional, 1)
})

test_that("bet-raise rates condition on legal opportunities", {
  results <- make_main_analysis_results()
  results$available_moves <- "Fold | Call | Raise 2"
  rates <- main_action_opportunity_rates(results)
  expect_equal(rates$n_valid, 2L)
  expect_equal(rates$n_bet_raise_chosen, 0L)
  expect_equal(rates$bet_raise_rate_given_opportunity, 0)
})
