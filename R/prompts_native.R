card_name <- function(card) {
  card <- normalize_card(card)
  rank <- substr(card, 1L, nchar(card) - 1L)
  suit <- substr(card, nchar(card), nchar(card))
  rank_names <- c("2" = "Two", "3" = "Three", "4" = "Four", "5" = "Five",
                  "6" = "Six", "7" = "Seven", "8" = "Eight", "9" = "Nine",
                  "T" = "Ten", "J" = "Jack", "Q" = "Queen", "K" = "King", "A" = "Ace")
  suit_names <- c(c = "Club", d = "Diamond", h = "Heart", s = "Spade")
  paste(rank_names[[rank]], "of", suit_names[[suit]])
}

holding_native <- function(cards) {
  paste(vapply(cards, card_name, character(1)), collapse = " and ")
}

join_english <- function(x) {
  x <- x[nzchar(x)]
  if (!length(x)) return("")
  if (length(x) == 1L) return(x)
  if (length(x) == 2L) return(paste(x, collapse = " and "))
  paste(paste(utils::head(x, -1L), collapse = ", "), "and", utils::tail(x, 1L))
}

format_preflop_action_native <- function(history) {
  if (length(history) != 1L || is.na(history) || !nzchar(history)) {
    return("there has been no action yet")
  }
  tokens <- strsplit(history, "/", fixed = TRUE)[[1]]
  if (length(tokens) %% 2L != 0L) stop("Malformed preflop action history.", call. = FALSE)
  positions <- tokens[seq.int(1L, length(tokens), by = 2L)]
  actions <- tokens[seq.int(2L, length(tokens), by = 2L)]
  phrases <- vapply(seq_along(positions), function(i) {
    action <- actions[i]
    if (grepl("^[0-9]+(?:\\.[0-9]+)?bb$", action, perl = TRUE)) {
      amount <- format_amount(as.numeric(sub("bb$", "", action)))
      return(paste(positions[i], "raises to", amount, "chips"))
    }
    switch(tolower(action),
      call = paste(positions[i], "calls"),
      check = paste(positions[i], "checks"),
      fold = paste(positions[i], "folds"),
      allin = paste(positions[i], "goes all in"),
      paste(positions[i], action)
    )
  }, character(1))
  join_english(phrases)
}

postflop_action_phrase <- function(token) {
  match <- regexec("^(OOP|IP)_(CHECK|CALL|FOLD|BET|RAISE)(?:_([0-9]+(?:\\.[0-9]+)?))?$",
                   token, perl = TRUE)
  parts <- regmatches(token, match)[[1]]
  if (!length(parts)) return(NULL)
  actor <- if (parts[2L] == "OOP") "the out-of-position player" else "the in-position player"
  action <- parts[3L]
  amount <- if (length(parts) >= 4L && !is.na(parts[4L]) && nzchar(parts[4L])) {
    format_amount(as.numeric(parts[4L]))
  } else {
    NULL
  }
  switch(action,
    CHECK = paste(actor, "checks"),
    CALL = paste(actor, "calls"),
    FOLD = paste(actor, "folds"),
    BET = paste(actor, "bets", amount, "chips"),
    RAISE = paste(actor, "raises to", amount, "chips")
  )
}

format_postflop_action_native <- function(state) {
  history <- state$postflop_action
  if (length(history) != 1L || is.na(history) || !nzchar(history)) return(character())
  tokens <- strsplit(history, "/", fixed = TRUE)[[1]]
  street <- 0L
  actions <- list(flop = character(), turn = character(), river = character())
  i <- 1L
  while (i <= length(tokens)) {
    token <- tokens[i]
    if (identical(token, "dealcards")) {
      street <- street + 1L
      i <- i + 2L
      next
    }
    phrase <- postflop_action_phrase(token)
    if (is.null(phrase)) stop("Malformed postflop action token: ", token, call. = FALSE)
    if (street < 1L) street <- 1L
    key <- c("flop", "turn", "river")[min(street, 3L)]
    actions[[key]] <- c(actions[[key]], phrase)
    i <- i + 1L
  }
  append_actions <- function(text, phrases) {
    if (!length(phrases)) return(text)
    paste0(text, " Then ", join_english(phrases), ".")
  }
  out <- character()
  if (length(state$board) >= 3L) {
    flop_cards <- paste(vapply(state$board[1:3], card_name, character(1)), collapse = ", ")
    text <- paste0("The flop comes ", flop_cards, ".")
    out <- c(out, append_actions(text, actions$flop))
  }
  if (length(state$board) >= 4L) {
    text <- paste0("The turn comes ", card_name(state$board[4L]), ".")
    out <- c(out, append_actions(text, actions$turn))
  }
  if (length(state$board) >= 5L) {
    text <- paste0("The river comes ", card_name(state$board[5L]), ".")
    out <- c(out, append_actions(text, actions$river))
  }
  out
}

available_moves_native <- function(moves) {
  phrases <- vapply(moves, function(move) {
    parts <- action_parts(move)
    if (parts$type == "raise" && !is.na(parts$amount)) {
      return(paste0("raise to ", format_amount(parts$amount), " chips"))
    }
    if (parts$type == "bet" && !is.na(parts$amount)) {
      return(paste0("bet ", format_amount(parts$amount), " chips"))
    }
    parts$type
  }, character(1))
  join_english(phrases)
}

render_pokerbench_native_prompt <- function(state) {
  history <- c(
    paste0("Before the flop, ", format_preflop_action_native(state$preflop_action), "."),
    format_postflop_action_native(state)
  )
  paste(c(
    "You are a specialist in playing 6-handed No Limit Texas Holdem. The following will be a game scenario and you need to make the optimal decision.",
    "Here is a game summary:",
    paste0("The small blind is ", format_amount(state$small_blind), " chips and the big blind is ", format_amount(state$big_blind), " chips. Everyone started with ", format_amount(state$starting_stack), " chips."),
    "The player positions involved in this game are UTG, HJ, CO, BTN, SB, BB.",
    paste0("In this hand, your position is ", state$hero_position, ", and your holding is [", holding_native(state$hero_holding), "]."),
    paste(history, collapse = "\n"),
    "Assume that all other players that are not mentioned folded.",
    "Now it is your turn to make a move.",
    paste0("To remind you, the current pot size is ", format_amount(state$pot_size), " chips, and your holding is [", holding_native(state$hero_holding), "]."),
    paste0("Available actions are: ", available_moves_native(state$available_moves), "."),
    "Decide on an action based on the strength of your hand, the board, your position, and actions before you. Do not explain your answer.",
    "Your optimal action is:"
  ), collapse = "\n\n")
}
