make_main_mechanism_results <- function() {
  data.frame(
    request_id = paste0("r", 1:6), state_id = "s1", model_id = "m1",
    prompt_family = "pokerbench-native",
    representation = c("original", "original", "suits", "suits", "chips", "chips"),
    repeat_index = rep(c(1, 2), 3),
    parse_status = c("ok", "no_match", "ok", "ok", "ok", "no_match"),
    parsed_action = c("fold", NA, "call", "call", "fold", NA),
    expected_label = "fold", label_agreement = c(TRUE, FALSE, FALSE, FALSE, TRUE, FALSE),
    mr_consistent = c(TRUE, NA, FALSE, NA, TRUE, NA),
    output_relation = c("identity", "identity", "identity", "identity", "chips", "chips"),
    scale_factor = c(1, 1, 1, 1, 2, 2), available_moves = "fold | call | raise 2",
    phase = "preflop", evaluation_at = "Preflop", stringsAsFactors = FALSE
  )
}

test_that("MR failures partition into protocol failure and valid action flip", {
  rows <- main_mr_failure_rows(make_main_mechanism_results())
  expect_equal(rows$failed, c(1, 1, 0, 1))
  expect_equal(rows$protocol_failure, c(0, 1, 0, 1))
  expect_equal(rows$valid_action_flip, c(1, 0, 0, 0))
  expect_true(all(rows$failed == rows$protocol_failure + rows$valid_action_flip))
  summary <- main_failure_summary(rows)
  expect_equal(summary$n_failures, 3L)
  expect_equal(summary$protocol_share_of_failures, 2 / 3)
  expect_equal(summary$valid_flip_share_of_failures, 1 / 3)
})

test_that("repeat failure decomposition separates stable and invalid pairs", {
  rows <- main_repeat_failure_rows(make_main_mechanism_results())
  rows <- rows[match(c("original", "suits", "chips"), rows$representation), ]
  expect_equal(rows$protocol_failure, c(1, 0, 1))
  expect_equal(rows$valid_action_flip, c(0, 0, 0))
  expect_equal(rows$failed, c(1, 0, 1))
})

test_that("valid repeated actions can flip independently of protocol", {
  results <- make_main_mechanism_results()[1:2, ]
  results$parse_status <- "ok"
  results$parsed_action <- c("fold", "call")
  rows <- main_repeat_failure_rows(results)
  expect_equal(rows$protocol_failure, 0)
  expect_equal(rows$valid_action_flip, 1)
  expect_equal(rows$failed, 1)
})

test_that("action distribution includes zero counts and computes entropy", {
  distribution <- main_action_distribution(make_main_mechanism_results())
  model <- distribution[distribution$source == "model", ]
  label <- distribution[distribution$source == "pokerbench_label", ]
  expect_equal(sum(model$n), 1L)
  expect_equal(model$proportion[model$action_class == "fold"], 1)
  expect_equal(model$proportion[model$action_class == "call"], 0)
  expect_equal(unique(model$shannon_entropy), 0)
  expect_equal(sum(label$n), 2L)
  expect_true(all(c("fold", "call", "check", "bet_or_raise", "allin") %in% model$action_class))
})
