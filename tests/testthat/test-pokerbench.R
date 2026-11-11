test_that("real PokerBench CSV samples parse into valid states", {
  pre_path <- file.path(project_root, "data/raw/pokerbench/preflop_1k_test_set_game_scenario_information.csv")
  post_path <- file.path(project_root, "data/raw/pokerbench/postflop_10k_test_set_game_scenario_information.csv")
  skip_if_not(file.exists(pre_path) && file.exists(post_path), "PokerBench files not downloaded")
  pre <- read_pokerbench_csv(pre_path, "preflop", 25)
  post <- read_pokerbench_csv(post_path, "postflop", 25)
  expect_length(pre, 25)
  expect_length(post, 25)
  expect_true(all(vapply(c(pre, post), function(state) {
    validate_poker_state(state)
    TRUE
  }, logical(1))))
  expect_equal(summarize_pokerbench(pre, "preflop")$n, 25)
  expect_equal(summarize_pokerbench(post, "postflop")$n, 25)
})

test_that("board is truncated to the evaluation street", {
  path <- file.path(project_root, "data/raw/pokerbench/postflop_10k_test_set_game_scenario_information.csv")
  skip_if_not(file.exists(path), "PokerBench files not downloaded")
  post <- read_pokerbench_csv(path, "postflop", 60)
  expect_equal(post[[57]]$evaluation_at, "Turn")
  expect_equal(post[[57]]$board, c("8h", "8c", "Tc", "As"))
  expect_equal(post[[57]]$hero_holding, c("Ac", "4d"))
})

test_that("JSON prompt-label files have the documented sizes", {
  pre_json <- file.path(project_root, "data/raw/pokerbench/preflop_1k_test_set_prompt_and_label.json")
  post_json <- file.path(project_root, "data/raw/pokerbench/postflop_10k_test_set_prompt_and_label.json")
  skip_if_not(file.exists(pre_json) && file.exists(post_json), "PokerBench files not downloaded")
  expect_equal(validate_json_labels(pre_json, 1000)$n, 1000)
  expect_equal(validate_json_labels(post_json, 10000)$n, 10000)
})
