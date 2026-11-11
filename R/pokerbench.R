parse_available_moves <- function(x) {
  matches <- regmatches(x, gregexpr("'[^']*'", x, perl = TRUE))[[1]]
  if (!length(matches)) stop("Cannot parse available moves: ", x, call. = FALSE)
  gsub("^'|'$", "", matches)
}

read_pokerbench_csv <- function(path, phase = c("preflop", "postflop"), limit = NULL) {
  phase <- match.arg(phase)
  if (!file.exists(path)) stop("Data file does not exist: ", path, call. = FALSE)
  dat <- utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE,
                         na.strings = c("NA"), colClasses = "character")
  if (!is.null(limit)) dat <- utils::head(dat, as.integer(limit))
  ids <- if (ncol(dat) && names(dat)[1L] == "") dat[[1L]] else seq_len(nrow(dat)) - 1L
  states <- vector("list", nrow(dat))
  for (i in seq_len(nrow(dat))) {
    tryCatch({
      if (phase == "preflop") {
        states[[i]] <- new_poker_state(
          id = sprintf("preflop-%04d", as.integer(ids[i])), phase = phase,
          hero_position = dat$hero_pos[i], hero_holding = split_cards(dat$hero_holding[i]),
          board = character(), preflop_action = dat$prev_line[i],
          postflop_action = NA_character_, evaluation_at = "Preflop",
          available_moves = parse_available_moves(dat$available_moves[i]),
          pot_size = as.numeric(dat$pot_size[i]), correct_decision = dat$correct_decision[i],
          raw = as.list(dat[i, , drop = FALSE])
        )
      } else {
        street <- tolower(dat$evaluation_at[i])
        board <- split_cards(dat$board_flop[i])
        if (street %in% c("turn", "river")) board <- c(board, split_cards(dat$board_turn[i]))
        if (street == "river") board <- c(board, split_cards(dat$board_river[i]))
        states[[i]] <- new_poker_state(
          id = sprintf("postflop-%04d", as.integer(ids[i])), phase = phase,
          hero_position = dat$hero_position[i], hero_holding = split_cards(dat$holding[i]),
          board = board, preflop_action = dat$preflop_action[i],
          postflop_action = dat$postflop_action[i], evaluation_at = dat$evaluation_at[i],
          aggressor_position = dat$aggressor_position[i],
          available_moves = parse_available_moves(dat$available_moves[i]),
          pot_size = as.numeric(dat$pot_size[i]), correct_decision = dat$correct_decision[i],
          raw = as.list(dat[i, , drop = FALSE])
        )
      }
    }, error = function(e) {
      stop("Failed to parse ", phase, " row ", i, ": ", conditionMessage(e), call. = FALSE)
    })
  }
  states
}

summarize_pokerbench <- function(states, phase) {
  decisions <- vapply(states, `[[`, character(1), "correct_decision")
  action_class <- vapply(decisions, function(x) action_parts(x)$type, character(1))
  data.frame(
    phase = phase, n = length(states),
    unique_ids = length(unique(vapply(states, `[[`, character(1), "id"))),
    fold = sum(action_class == "fold"), call = sum(action_class == "call"),
    check = sum(action_class == "check"),
    bet_raise = sum(action_class %in% c("bet", "raise")),
    all_in = sum(action_class == "allin"),
    other = sum(!action_class %in% c("fold", "call", "check", "bet", "raise", "allin")),
    stringsAsFactors = FALSE
  )
}

validate_json_labels <- function(path, expected_n) {
  dat <- jsonlite::fromJSON(path, simplifyVector = TRUE)
  if (nrow(dat) != expected_n) stop("Unexpected JSON row count in ", path, call. = FALSE)
  if (!all(c("instruction", "output") %in% names(dat))) {
    stop("JSON labels must contain instruction and output.", call. = FALSE)
  }
  if (any(!nzchar(dat$instruction)) || any(!nzchar(dat$output))) {
    stop("JSON contains empty instructions or labels.", call. = FALSE)
  }
  data.frame(path = path, n = nrow(dat), stringsAsFactors = FALSE)
}
