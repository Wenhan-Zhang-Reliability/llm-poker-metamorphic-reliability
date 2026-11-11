test_that("reference mock agent passes strict metamorphic relations", {
  state <- make_fixture_state()
  permutation <- c(c = "d", d = "h", h = "s", s = "c")
  transformed <- transform_suits(state, permutation)
  result <- evaluate_metamorphic_response(
    state, transformed, mock_reference_agent(state), mock_reference_agent(transformed)
  )
  expect_true(result$original_label_agreement)
  expect_true(result$transformed_label_agreement)
  expect_true(result$mr_consistent)
  expect_true(result$transformed_output_legal)
})

test_that("raw-card fault is caught by suit transformation", {
  state <- make_fixture_state()
  agent <- make_raw_card_agent(state)
  permutation <- c(c = "d", d = "h", h = "s", s = "c")
  transformed <- transform_suits(state, permutation)
  result <- evaluate_metamorphic_response(state, transformed, agent(state), agent(transformed))
  expect_false(result$mr_consistent)
  expect_false(result$transformed_label_agreement)
})

test_that("unscaled fault is caught by chip transformation", {
  state <- make_fixture_state()
  agent <- make_unscaled_agent(state)
  transformed <- transform_chips(state, 2)
  result <- evaluate_metamorphic_response(
    state, transformed, agent(state), agent(transformed),
    output_relation = "chips", factor = 2
  )
  expect_equal(result$expected_output, "Bet 40")
  expect_false(result$mr_consistent)
  expect_false(result$transformed_label_agreement)
  expect_false(result$transformed_output_legal)
})

test_that("format fault is caught by JSON presentation", {
  state <- make_fixture_state()
  agent <- make_format_sensitive_agent(state)
  transformed <- transform_presentation(state, "json", rev(names(public_state(state))))
  result <- evaluate_metamorphic_response(state, transformed, agent(state), agent(transformed))
  expect_false(result$mr_consistent)
  expect_false(result$transformed_label_agreement)
})

test_that("action comparison is numeric rather than formatting dependent", {
  expect_true(actions_equal("Bet 20", "bet 20.0"))
  expect_true(actions_equal("10.0bb", "raise 10.0"))
  expect_equal(scale_action_label("10.0bb", 2), "20bb")
  expect_false(actions_equal("Bet 20", "Raise 20"))
  expect_true(action_in_set("bet 20.0", c("Check", "Bet 20")))
})
