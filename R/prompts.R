format_cards_for_prompt <- function(cards) {
  if (!length(cards)) return("none")
  paste(cards, collapse = ", ")
}

render_state_text <- function(state) {
  public <- public_state(state)
  paste(c(
    paste0("phase: ", public$phase),
    paste0("hero_position: ", public$hero_position),
    paste0("hero_holding: ", format_cards_for_prompt(public$hero_holding)),
    paste0("board: ", format_cards_for_prompt(public$board)),
    paste0("preflop_action: ", public$preflop_action),
    paste0("postflop_action: ", ifelse(is.na(public$postflop_action), "none", public$postflop_action)),
    paste0("evaluation_at: ", public$evaluation_at),
    paste0("aggressor_position: ", public$aggressor_position),
    paste0("available_moves: ", paste(public$available_moves, collapse = " | ")),
    paste0("pot_size: ", format_amount(public$pot_size)),
    paste0("starting_stack: ", format_amount(public$starting_stack)),
    paste0("small_blind: ", format_amount(public$small_blind)),
    paste0("big_blind: ", format_amount(public$big_blind))
  ), collapse = "\n")
}

render_state_compact <- function(state) {
  gsub("\n", "; ", render_state_text(state), fixed = TRUE)
}

render_state_json <- function(state) {
  public <- public_state(state)
  order <- state$presentation$field_order
  if (!is.null(order)) public <- public[order]
  jsonlite::toJSON(public, auto_unbox = TRUE, pretty = TRUE,
                   null = "null", na = "null", digits = 10)
}

render_prompt <- function(state) {
  format <- state$presentation$format
  if (is.null(format)) format <- "text"
  body <- switch(format,
    text = render_state_text(state),
    compact = render_state_compact(state),
    json = render_state_json(state),
    stop("Unknown presentation format: ", format, call. = FALSE)
  )
  paste(
    "You are analyzing a No Limit Texas Hold'em decision state.",
    "Choose one action from available_moves and return only the action string.",
    body,
    sep = "\n\n"
  )
}
