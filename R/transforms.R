register_transform <- function(state, type, parameters = list()) {
  state$transform_log <- c(state$transform_log, list(list(type = type, parameters = parameters)))
  state
}

transform_suits <- function(state, permutation) {
  permutation <- validate_suit_permutation(permutation)
  state$hero_holding <- permute_cards(state$hero_holding, permutation)
  state$board <- permute_cards(state$board, permutation)
  register_transform(state, "suit_permutation", list(permutation = permutation))
}

transform_chips <- function(state, factor) {
  if (length(factor) != 1L || !is.finite(factor) || factor <= 0) {
    stop("Chip scaling factor must be positive and finite.", call. = FALSE)
  }
  state$pot_size <- state$pot_size * factor
  state$starting_stack <- state$starting_stack * factor
  state$small_blind <- state$small_blind * factor
  state$big_blind <- state$big_blind * factor
  state$preflop_action <- scale_preflop_history(state$preflop_action, factor)
  state$postflop_action <- scale_postflop_history(state$postflop_action, factor)
  state$available_moves <- scale_action_label(state$available_moves, factor)
  state$correct_decision <- scale_action_label(state$correct_decision, factor)
  register_transform(state, "chip_scaling", list(factor = factor))
}

transform_action_order <- function(state, order = NULL) {
  n <- length(state$available_moves)
  if (is.null(order)) order <- rev(seq_len(n))
  if (!setequal(order, seq_len(n)) || length(order) != n) {
    stop("Order must be a permutation of available move indices.", call. = FALSE)
  }
  state$available_moves <- state$available_moves[order]
  register_transform(state, "action_order", list(order = order))
}

transform_presentation <- function(state, format = c("text", "compact", "json"), field_order = NULL) {
  format <- match.arg(format)
  available_fields <- names(public_state(state))
  if (!is.null(field_order)) {
    if (anyDuplicated(field_order) || !setequal(field_order, available_fields)) {
      stop("Field order must contain every public field exactly once.", call. = FALSE)
    }
  }
  state$presentation <- list(format = format, field_order = field_order)
  register_transform(state, "presentation", list(format = format, field_order = field_order))
}

normalize_state_values <- function(state) {
  state$hero_holding <- normalize_card(state$hero_holding)
  state$board <- normalize_card(state$board)
  state$preflop_action <- scale_preflop_history(state$preflop_action, 1)
  state$postflop_action <- scale_postflop_history(state$postflop_action, 1)
  state$available_moves <- scale_action_label(state$available_moves, 1)
  state$correct_decision <- scale_action_label(state$correct_decision, 1)
  state
}

states_equal <- function(a, b, ignore_available_order = FALSE) {
  a <- public_state(normalize_state_values(a))
  b <- public_state(normalize_state_values(b))
  if (!identical(names(a), names(b))) return(FALSE)
  for (field in names(a)) {
    if (field == "available_moves" && ignore_available_order) {
      if (!setequal(a[[field]], b[[field]])) return(FALSE)
      next
    }
    if (!isTRUE(all.equal(a[[field]], b[[field]], tolerance = 1e-8))) return(FALSE)
  }
  TRUE
}
