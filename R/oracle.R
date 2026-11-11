mr_checks <- function(original, transformed, relation = c("suits", "chips", "action_order", "presentation"),
                      permutation = NULL, factor = NULL) {
  relation <- match.arg(relation)
  validate_poker_state(original)
  validate_poker_state(transformed)
  checks <- c(
    unique_cards = !anyDuplicated(c(transformed$hero_holding, transformed$board)),
    position_preserved = identical(original$hero_position, transformed$hero_position),
    evaluation_preserved = identical(original$evaluation_at, transformed$evaluation_at)
  )
  if (relation == "suits") {
    expected <- transform_suits(original, permutation)
    checks <- c(checks, state_matches_permutation = states_equal(expected, transformed))
  } else if (relation == "chips") {
    expected <- transform_chips(original, factor)
    checks <- c(checks, state_matches_scaling = states_equal(expected, transformed))
  } else if (relation == "action_order") {
    checks <- c(checks,
      same_available_set = setequal(original$available_moves, transformed$available_moves),
      state_otherwise_preserved = states_equal(original, transformed, ignore_available_order = TRUE)
    )
  } else {
    checks <- c(checks, public_state_preserved = states_equal(original, transformed))
  }
  checks
}

assert_mr_checks <- function(checks) {
  if (!all(checks)) {
    stop("Metamorphic checks failed: ", paste(names(checks)[!checks], collapse = ", "), call. = FALSE)
  }
  invisible(TRUE)
}

assert_round_trip <- function(original, restored, ignore_available_order = FALSE) {
  if (!states_equal(original, restored, ignore_available_order = ignore_available_order)) {
    stop("Round-trip transformation did not restore the original state.", call. = FALSE)
  }
  invisible(TRUE)
}

map_output <- function(output, relation = c("identity", "chips"), factor = NULL) {
  relation <- match.arg(relation)
  if (relation == "identity") return(output)
  if (is.null(factor)) stop("Chip output mapping requires a factor.", call. = FALSE)
  scale_action_label(output, factor)
}

evaluate_metamorphic_response <- function(original_state, transformed_state,
                                          original_output, transformed_output,
                                          output_relation = c("identity", "chips"), factor = NULL) {
  output_relation <- match.arg(output_relation)
  expected_output <- map_output(original_output, output_relation, factor)
  list(
    original_label_agreement = actions_equal(original_output, original_state$correct_decision),
    transformed_label_agreement = actions_equal(transformed_output, transformed_state$correct_decision),
    mr_consistent = actions_equal(expected_output, transformed_output),
    transformed_output_legal = action_in_set(transformed_output, transformed_state$available_moves),
    expected_output = expected_output
  )
}
