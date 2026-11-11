format_amount <- function(x) {
  if (length(x) != 1L || !is.finite(x)) stop("Amount must be finite.", call. = FALSE)
  out <- sprintf("%.8f", x)
  out <- sub("0+$", "", out)
  out <- sub("\\.$", "", out)
  if (identical(out, "-0")) out <- "0"
  out
}

scale_action_label <- function(action, factor = 1) {
  vapply(action, function(x) {
    x <- trimws(x)
    if (grepl("^[0-9]+(?:\\.[0-9]+)?bb$", x, perl = TRUE)) {
      amount <- as.numeric(sub("bb$", "", x))
      return(paste0(format_amount(amount * factor), "bb"))
    }
    match <- regexec("^((?:bet|raise)[[:space:]]+)([0-9]+(?:\\.[0-9]+)?)$",
                     x, ignore.case = TRUE, perl = TRUE)
    parts <- regmatches(x, match)[[1]]
    if (!length(parts)) return(x)
    paste0(parts[2L], format_amount(as.numeric(parts[3L]) * factor))
  }, character(1), USE.NAMES = FALSE)
}

scale_preflop_history <- function(history, factor = 1) {
  if (length(history) != 1L || is.na(history) || !nzchar(history)) return(history)
  tokens <- strsplit(history, "/", fixed = TRUE)[[1]]
  tokens <- vapply(tokens, function(token) {
    if (grepl("^[0-9]+(?:\\.[0-9]+)?bb$", token, perl = TRUE)) {
      amount <- as.numeric(sub("bb$", "", token))
      return(paste0(format_amount(amount * factor), "bb"))
    }
    token
  }, character(1), USE.NAMES = FALSE)
  paste(tokens, collapse = "/")
}

scale_postflop_history <- function(history, factor = 1) {
  if (length(history) != 1L || is.na(history) || !nzchar(history)) return(history)
  tokens <- strsplit(history, "/", fixed = TRUE)[[1]]
  tokens <- vapply(tokens, function(token) {
    match <- regexec("^(.*_(?:BET|RAISE)_)([0-9]+(?:\\.[0-9]+)?)$",
                     token, ignore.case = TRUE, perl = TRUE)
    parts <- regmatches(token, match)[[1]]
    if (!length(parts)) return(token)
    paste0(parts[2L], format_amount(as.numeric(parts[3L]) * factor))
  }, character(1), USE.NAMES = FALSE)
  paste(tokens, collapse = "/")
}

action_parts <- function(action) {
  x <- gsub("[[:space:]]+", " ", trimws(action))
  lower <- tolower(x)
  if (lower %in% c("allin", "all in", "all-in")) {
    return(list(type = "allin", amount = NA_real_))
  }
  if (grepl("^[0-9]+(?:\\.[0-9]+)?bb$", lower, perl = TRUE)) {
    return(list(type = "raise", amount = as.numeric(sub("bb$", "", lower))))
  }
  if (grepl("^(bet|raise) [0-9]", lower, perl = TRUE)) {
    type <- sub(" .*$", "", lower)
    amount <- as.numeric(sub("^[^ ]+ ", "", lower))
    return(list(type = type, amount = amount))
  }
  list(type = sub(" .*$", "", lower), amount = NA_real_)
}

actions_equal <- function(a, b, tolerance = 1e-8) {
  pa <- action_parts(a)
  pb <- action_parts(b)
  if (!identical(pa$type, pb$type)) return(FALSE)
  if (is.na(pa$amount) && is.na(pb$amount)) return(TRUE)
  if (is.na(pa$amount) || is.na(pb$amount)) return(FALSE)
  isTRUE(abs(pa$amount - pb$amount) <= tolerance)
}

action_in_set <- function(action, candidates) {
  any(vapply(candidates, function(candidate) actions_equal(action, candidate), logical(1)))
}
