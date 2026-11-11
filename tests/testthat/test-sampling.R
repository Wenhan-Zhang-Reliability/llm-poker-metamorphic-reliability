test_that("pilot sampling is reproducible and balanced across strata", {
  fixtures <- make_pilot_state_set()
  first <- pilot_sample_states(fixtures$preflop, fixtures$postflop, 40, 120, seed = 7)
  second <- pilot_sample_states(fixtures$preflop, fixtures$postflop, 40, 120, seed = 7)
  other <- pilot_sample_states(fixtures$preflop, fixtures$postflop, 40, 120, seed = 8)
  expect_equal(length(first$states), 160)
  expect_equal(length(first$preflop), 40)
  expect_equal(length(first$postflop), 120)
  expect_identical(vapply(first$states, `[[`, "", "id"),
                   vapply(second$states, `[[`, "", "id"))
  expect_false(identical(vapply(first$states, `[[`, "", "id"),
                         vapply(other$states, `[[`, "", "id")))
  expect_equal(anyDuplicated(vapply(first$states, `[[`, "", "id")), 0L)
  expect_equal(sum(first$design$sampled), 160)
  classes <- vapply(first$states, function(state) label_action_class(state$correct_decision), "")
  totals <- table(factor(classes, levels = c("fold", "call", "check", "bet-or-raise")))
  expect_lte(max(totals) - min(totals), 1L)
})

test_that("sampling respects availability and leaves states untouched", {
  fixtures <- make_pilot_state_set(12, 30)
  sampled <- pilot_sample_states(fixtures$preflop, fixtures$postflop, 50, 150, seed = 11)
  expect_equal(length(sampled$states), 42)
  expect_true(all(sampled$design$sampled <= sampled$design$available))
  expect_identical(fixtures$preflop[[1]]$hero_holding, c("Ah", "Kd"))
  expect_false(inherits(sampled$preflop[[1]]$transform_log, "list"))
})

test_that("pilot matrix has 6400 unique rows for the default design", {
  fixtures <- make_pilot_state_set()
  sampled <- pilot_sample_states(fixtures$preflop, fixtures$postflop, 50, 150, seed = 3)
  pilot_matrix <- build_pilot_matrix(sampled$states, pilot_models(), repeats = 2)
  expect_equal(nrow(pilot_matrix), 6400)
  expect_equal(length(unique(pilot_matrix$request_id)), 6400)
  expect_setequal(unique(pilot_matrix$representation),
                  c("original", "suits", "chips", "json"))
  expect_equal(length(unique(pilot_matrix$model_id)), 4)
  expect_equal(anyDuplicated(pilot_matrix$request_id), 0L)
  expect_equal(sum(pilot_matrix$representation == "chips" & pilot_matrix$scale_factor == 2), 1600)
})

test_that("representations use the fixed suit permutation, chip factor and JSON order", {
  fixtures <- make_pilot_state_set(4, 0)
  sampled <- pilot_sample_states(fixtures$preflop, fixtures$postflop, 4, 0, seed = 2)
  state <- sampled$states[[4]]
  pilot_matrix <- build_pilot_matrix(sampled$states, pilot_models()[1, , drop = FALSE], repeats = 1)
  rows <- pilot_matrix[pilot_matrix$state_id == state$id, , drop = FALSE]
  expect_equal(rows$suit_permutation[rows$representation == "suits"], "c->d,d->h,h->s,s->c")
  expect_equal(unique(rows$suit_permutation[rows$representation != "suits"]), "")
  expect_match(rows$prompt[rows$representation == "suits"], "As, Kh", fixed = TRUE)
  expect_false(grepl("Ah, Kd", rows$prompt[rows$representation == "suits"], fixed = TRUE))
  expect_match(rows$prompt[rows$representation == "chips"], "Bet 40", fixed = TRUE)
  expect_equal(rows$expected_label[rows$representation == "chips"], "Bet 40")
  expect_equal(rows$output_relation[rows$representation == "chips"], "chips")
  expect_equal(rows$output_relation[rows$representation == "original"], "identity")
  json_prompt <- rows$prompt[rows$representation == "json"]
  field_order <- rev(names(public_state(state)))
  positions <- vapply(field_order, function(field) {
    regexpr(paste0("\"", field, "\""), json_prompt, fixed = TRUE)[1]
  }, integer(1))
  expect_true(all(positions > 0))
  expect_true(all(diff(positions) > 0))
  expect_equal(length(unique(rows$prompt[rows$representation == "original"])), 1)
  expect_equal(nrow(rows), 4)
})
