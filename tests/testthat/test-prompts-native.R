test_that("PokerBench-style prompt renders natural cards and preflop history", {
  state <- make_fixture_state()
  state$preflop_action <- "HJ/2.0bb/BB/call"
  prompt <- render_pokerbench_native_prompt(state)
  expect_match(prompt, "specialist in playing 6-handed No Limit Texas Holdem", fixed = TRUE)
  expect_match(prompt, "Ace of Heart and King of Diamond", fixed = TRUE)
  expect_match(prompt, "HJ raises to 2 chips and BB calls", fixed = TRUE)
  expect_match(prompt, "Available actions are: check and bet 20 chips", fixed = TRUE)
  expect_false(grepl("correct_decision", prompt, fixed = TRUE))
})

test_that("native prompt respects suit and chip transformations", {
  state <- make_fixture_state()
  permutation <- c(c = "d", d = "h", h = "s", s = "c")
  suited <- transform_suits(state, permutation)
  expect_match(render_pokerbench_native_prompt(suited), "Ace of Spade and King of Heart", fixed = TRUE)
  scaled <- transform_chips(state, 2)
  prompt <- render_pokerbench_native_prompt(scaled)
  expect_match(prompt, "current pot size is 64 chips", fixed = TRUE)
  expect_match(prompt, "bet 40 chips", fixed = TRUE)
})

test_that("native postflop history is grouped by street", {
  state <- make_fixture_state()
  prompt <- render_pokerbench_native_prompt(state)
  expect_match(prompt, "The flop comes Queen of Spade, Seven of Heart, Two of Diamond.", fixed = TRUE)
  expect_match(prompt, "the out-of-position player checks, the in-position player bets 5 chips and the out-of-position player calls", fixed = TRUE)
})
