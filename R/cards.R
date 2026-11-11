normalize_card <- function(card) {
  vapply(card, function(x) {
    if (length(x) != 1L || is.na(x) || !nzchar(trimws(x))) {
      stop("Card must be a non-empty scalar string.", call. = FALSE)
    }
    x <- trimws(x)
    suit <- tolower(substr(x, nchar(x), nchar(x)))
    rank <- toupper(substr(x, 1L, nchar(x) - 1L))
    if (identical(rank, "10")) rank <- "T"
    if (!rank %in% c("2", "3", "4", "5", "6", "7", "8", "9", "T", "J", "Q", "K", "A")) {
      stop("Invalid card rank: ", rank, call. = FALSE)
    }
    if (!suit %in% c("c", "d", "h", "s")) {
      stop("Invalid card suit: ", suit, call. = FALSE)
    }
    paste0(rank, suit)
  }, character(1), USE.NAMES = FALSE)
}

split_cards <- function(x) {
  if (is.null(x) || length(x) == 0L) return(character())
  if (length(x) > 1L) return(normalize_card(x))
  if (is.na(x) || !nzchar(trimws(x))) return(character())
  x <- gsub("10", "T", trimws(x), fixed = TRUE)
  if (nchar(x) %% 2L != 0L) stop("Cannot split card string: ", x, call. = FALSE)
  starts <- seq.int(1L, nchar(x), by = 2L)
  normalize_card(substring(x, starts, starts + 1L))
}

validate_suit_permutation <- function(permutation) {
  suits <- c("c", "d", "h", "s")
  if (is.null(names(permutation)) || !setequal(names(permutation), suits)) {
    stop("Permutation names must be c, d, h, s.", call. = FALSE)
  }
  permutation <- permutation[suits]
  if (!setequal(unname(permutation), suits)) {
    stop("Permutation must map each suit to a unique suit.", call. = FALSE)
  }
  permutation
}

permute_cards <- function(cards, permutation) {
  permutation <- validate_suit_permutation(permutation)
  cards <- normalize_card(cards)
  vapply(cards, function(card) {
    suit <- substr(card, nchar(card), nchar(card))
    paste0(substr(card, 1L, nchar(card) - 1L), unname(permutation[suit]))
  }, character(1), USE.NAMES = FALSE)
}

invert_suit_permutation <- function(permutation) {
  permutation <- validate_suit_permutation(permutation)
  inverse <- stats::setNames(names(permutation), unname(permutation))
  inverse[c("c", "d", "h", "s")]
}
