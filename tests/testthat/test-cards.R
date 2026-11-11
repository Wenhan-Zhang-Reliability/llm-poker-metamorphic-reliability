test_that("cards are parsed and normalized", {
  expect_equal(normalize_card("10H"), "Th")
  expect_equal(split_cards("KdKc"), c("Kd", "Kc"))
  expect_equal(split_cards("10h9s"), c("Th", "9s"))
  expect_equal(split_cards(character()), character())
  expect_error(normalize_card("1h"), "Invalid card rank")
})

test_that("suit permutations are reversible", {
  permutation <- c(c = "d", d = "h", h = "s", s = "c")
  cards <- c("Kd", "Kc", "Qs", "7h")
  transformed <- permute_cards(cards, permutation)
  expect_equal(transformed, c("Kh", "Kd", "Qc", "7s"))
  expect_equal(permute_cards(transformed, invert_suit_permutation(permutation)), cards)
  expect_error(validate_suit_permutation(c(c = "d", d = "d", h = "s", s = "c")), "unique")
})
