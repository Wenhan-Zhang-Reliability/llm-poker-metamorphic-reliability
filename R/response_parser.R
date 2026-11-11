canonicalize_numbers <- function(x) {
  matches <- gregexpr("[0-9]+(?:\\.[0-9]+)?", x, perl = TRUE)
  values <- regmatches(x, matches)[[1]]
  if (!length(values)) return(x)
  regmatches(x, matches) <- list(vapply(values, function(value) {
    format_amount(as.numeric(value))
  }, character(1)))
  x
}

canonicalize_action_text <- function(text) {
  x <- tolower(paste(text, collapse = " "))
  x <- gsub("[`\"'\u201c\u201d\u2018\u2019]", "", x, perl = TRUE)
  x <- gsub("\\$", "", x)
  x <- gsub("(?<=\\d),(?=\\d)", "", x, perl = TRUE)
  x <- gsub("(?<![0-9])\\.|\\.(?![0-9])", " ", x, perl = TRUE)
  x <- gsub("[,:;!?]", " ", x)
  x <- gsub("[[:space:]]+", " ", x)
  x <- trimws(x)
  x <- canonicalize_numbers(x)
  trimws(gsub("[[:space:]]+", " ", x))
}

escape_regex <- function(x) {
  gsub("([][{}()+*^$|\\\\?.])", "\\\\\\1", x)
}

action_match_pattern <- function(action) {
  parts <- action_parts(action)
  type <- parts$type
  if (type %in% c("fold", "call", "check")) return(paste0("\\b", type, "\\b"))
  if (type == "allin") return("\\ball(?:[- ]?in)\\b")
  amount <- if (is.na(parts$amount)) NULL else escape_regex(format_amount(parts$amount))
  if (is.null(amount)) return(paste0("\\b", escape_regex(tolower(action)), "\\b"))
  if (type == "bet") {
    return(paste0("\\bbet(?:\\s+to)?\\s+", amount, "(?![.0-9])\\b"))
  }
  if (type == "raise") {
    return(paste0("(?:\\braise(?:\\s+to)?\\s+", amount, "(?![.0-9])\\b|\\b",
                  amount, "\\s*bb\\b)"))
  }
  paste0("\\b", escape_regex(tolower(trimws(action))), "\\b")
}

parse_model_action <- function(text, available_moves) {
  moves <- as.character(available_moves)
  no_match <- function(status = "no_match", candidates = character()) {
    list(status = status, action = NA_character_, matched_candidates = candidates,
         match_type = NA_character_)
  }
  if (!length(moves)) return(no_match())
  if (length(text) != 1L || is.na(text) || !nzchar(trimws(text))) return(no_match())
  trimmed <- trimws(text)
  exact <- which(moves == trimmed)
  if (length(exact) == 1L) {
    return(list(status = "ok", action = moves[exact], matched_candidates = moves[exact],
                match_type = "exact"))
  }
  if (length(exact) > 1L) {
    return(no_match("ambiguous", moves[exact]))
  }
  normalized <- canonicalize_action_text(text)
  matched <- which(vapply(moves, function(move) {
    grepl(action_match_pattern(move), normalized, perl = TRUE)
  }, logical(1)))
  if (length(matched) == 1L) {
    return(list(status = "ok", action = moves[matched], matched_candidates = moves[matched],
                match_type = "normalized"))
  }
  if (length(matched) > 1L) {
    return(no_match("ambiguous", moves[matched]))
  }
  no_match()
}
