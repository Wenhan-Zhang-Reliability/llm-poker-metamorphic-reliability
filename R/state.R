new_poker_state <- function(id, phase, hero_position, hero_holding,
                            board = character(), preflop_action = "",
                            postflop_action = NA_character_, evaluation_at = phase,
                            aggressor_position = NA_character_, available_moves,
                            pot_size, correct_decision, starting_stack = 100,
                            small_blind = 0.5, big_blind = 1, raw = list()) {
  state <- list(
    id = as.character(id), phase = phase,
    hero_position = hero_position,
    hero_holding = normalize_card(hero_holding),
    board = normalize_card(board),
    preflop_action = preflop_action,
    postflop_action = postflop_action,
    evaluation_at = evaluation_at,
    aggressor_position = aggressor_position,
    available_moves = as.character(available_moves),
    pot_size = as.numeric(pot_size),
    correct_decision = as.character(correct_decision),
    starting_stack = as.numeric(starting_stack),
    small_blind = as.numeric(small_blind),
    big_blind = as.numeric(big_blind),
    presentation = list(format = "text", field_order = NULL),
    raw = raw
  )
  class(state) <- "poker_state"
  validate_poker_state(state)
  state
}

validate_poker_state <- function(state) {
  required <- c("id", "phase", "hero_position", "hero_holding", "board",
                "preflop_action", "available_moves", "pot_size",
                "correct_decision", "starting_stack", "small_blind", "big_blind")
  missing_fields <- setdiff(required, names(state))
  if (length(missing_fields)) stop("Missing state fields: ", paste(missing_fields, collapse = ", "), call. = FALSE)
  if (!state$phase %in% c("preflop", "postflop")) stop("Unknown phase: ", state$phase, call. = FALSE)
  if (length(state$hero_holding) != 2L) stop("Hero holding must contain two cards.", call. = FALSE)
  if (length(state$board) > 5L) stop("Board cannot contain more than five cards.", call. = FALSE)
  if (anyDuplicated(c(state$hero_holding, state$board))) stop("Duplicate card in hero holding and board.", call. = FALSE)
  if (!length(state$available_moves)) stop("Available moves cannot be empty.", call. = FALSE)
  if (anyDuplicated(state$available_moves)) stop("Available moves must be unique.", call. = FALSE)
  if (length(state$pot_size) != 1L || !is.finite(state$pot_size) || state$pot_size < 0) {
    stop("Pot size must be a finite non-negative number.", call. = FALSE)
  }
  numeric_positive <- c(state$starting_stack, state$small_blind, state$big_blind)
  if (any(!is.finite(numeric_positive)) || any(numeric_positive <= 0)) {
    stop("Stack and blinds must be finite positive numbers.", call. = FALSE)
  }
  if (length(state$correct_decision) != 1L || !nzchar(state$correct_decision)) {
    stop("Correct decision must be one non-empty string.", call. = FALSE)
  }
  invisible(TRUE)
}

public_state <- function(state) {
  fields <- list(
    id = state$id,
    phase = state$phase,
    hero_position = state$hero_position,
    hero_holding = state$hero_holding,
    board = state$board,
    preflop_action = state$preflop_action,
    postflop_action = state$postflop_action,
    evaluation_at = state$evaluation_at,
    aggressor_position = state$aggressor_position,
    available_moves = state$available_moves,
    pot_size = state$pot_size,
    starting_stack = state$starting_stack,
    small_blind = state$small_blind,
    big_blind = state$big_blind
  )
  fields
}

state_signature <- function(state) {
  public <- public_state(state)
  public$presentation <- NULL
  public
}
