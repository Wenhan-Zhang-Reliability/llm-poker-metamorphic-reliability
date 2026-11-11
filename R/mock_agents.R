alternative_action <- function(state) {
  candidates <- state$available_moves
  for (candidate in candidates) {
    if (!actions_equal(candidate, state$correct_decision)) return(candidate)
  }
  "invalid_action"
}

mock_reference_agent <- function(state) {
  state$correct_decision
}

make_raw_card_agent <- function(reference_state) {
  force(reference_state)
  function(state) {
    same_cards <- identical(state$hero_holding, reference_state$hero_holding) &&
      identical(state$board, reference_state$board)
    if (same_cards) reference_state$correct_decision else alternative_action(state)
  }
}

make_unscaled_agent <- function(reference_state) {
  force(reference_state)
  function(state) reference_state$correct_decision
}

make_format_sensitive_agent <- function(reference_state) {
  force(reference_state)
  function(state) {
    format <- state$presentation$format
    if (is.null(format)) format <- "text"
    if (identical(format, "text")) state$correct_decision else alternative_action(state)
  }
}
