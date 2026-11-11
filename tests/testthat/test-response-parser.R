test_that("parser accepts exact and normalized legal actions", {
  moves <- c("Fold", "Call", "Bet 20", "Raise 40")
  expect_equal(parse_model_action("Bet 20", moves)$status, "ok")
  expect_equal(parse_model_action("Bet 20", moves)$action, "Bet 20")
  expect_equal(parse_model_action("Bet 20", moves)$match_type, "exact")
  expect_equal(parse_model_action("bet 20.0", moves)$action, "Bet 20")
  expect_equal(parse_model_action("I choose BET 20.", moves)$action, "Bet 20")
  expect_equal(parse_model_action("Bet $20", moves)$action, "Bet 20")
  expect_equal(parse_model_action("raise to 40", moves)$action, "Raise 40")
  expect_equal(parse_model_action("40bb", moves)$action, "Raise 40")
  expect_equal(parse_model_action("call", moves)$action, "Call")
})

test_that("parser returns no_match when no legal action is present", {
  moves <- c("Fold", "Call", "Bet 20", "Raise 40")
  result <- parse_model_action("I would check", moves)
  expect_equal(result$status, "no_match")
  expect_true(is.na(result$action))
  expect_length(result$matched_candidates, 0)
  expect_equal(parse_model_action("", moves)$status, "no_match")
  expect_equal(parse_model_action("Bet 33", moves)$status, "no_match")
})

test_that("parser refuses to choose between multiple candidates", {
  moves <- c("Fold", "Call", "Bet 20", "Raise 40")
  result <- parse_model_action("Call or fold", moves)
  expect_equal(result$status, "ambiguous")
  expect_true(is.na(result$action))
  expect_setequal(result$matched_candidates, c("Fold", "Call"))
  result <- parse_model_action("Bet 20 and Raise 40", moves)
  expect_equal(result$status, "ambiguous")
  expect_setequal(result$matched_candidates, c("Bet 20", "Raise 40"))
})

test_that("decimal amounts are matched numerically, not truncated", {
  moves <- c("Bet 20", "Bet 20.5", "Raise 40")
  expect_equal(parse_model_action("Bet 20.50", moves)$action, "Bet 20.5")
  expect_equal(parse_model_action("Bet 20.5", moves)$action, "Bet 20.5")
  expect_equal(parse_model_action("Bet 20.0", moves)$action, "Bet 20")
  expect_equal(parse_model_action("Raise 40.5", moves)$status, "no_match")
})

test_that("exact matching wins over ambiguous normalized matching", {
  moves <- c("Bet 20", "bet 20")
  result <- parse_model_action("bet 20", moves)
  expect_equal(result$status, "ok")
  expect_equal(result$match_type, "exact")
  expect_equal(result$action, "bet 20")
})
