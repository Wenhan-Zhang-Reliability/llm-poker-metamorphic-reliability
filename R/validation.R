relation_error <- function(original, relation, permutation, factor) {
  tryCatch({
    transformed <- switch(relation,
      suits = transform_suits(original, permutation),
      chips = transform_chips(original, factor),
      action_order = transform_action_order(original),
      presentation = transform_presentation(original, "json", rev(names(public_state(original))))
    )
    checks <- mr_checks(original, transformed, relation, permutation = permutation, factor = factor)
    if (!all(checks)) return(paste(names(checks)[!checks], collapse = ", "))
    NULL
  }, error = function(e) conditionMessage(e))
}

validate_transformations <- function(states, phase) {
  permutation <- c(c = "d", d = "h", h = "s", s = "c")
  relations <- c("suits", "chips", "action_order", "presentation")
  failures <- list()
  counts <- stats::setNames(rep.int(0L, length(relations)), relations)
  for (state in states) {
    for (relation in relations) {
      error <- relation_error(state, relation, permutation, 2)
      if (!is.null(error)) {
        counts[relation] <- counts[relation] + 1L
        failures[[length(failures) + 1L]] <- data.frame(
          id = state$id, relation = relation, error = error,
          stringsAsFactors = FALSE
        )
      }
    }
  }
  list(
    summary = data.frame(
      phase = phase, n = length(states),
      suits_failures = unname(counts["suits"]),
      chips_failures = unname(counts["chips"]),
      action_order_failures = unname(counts["action_order"]),
      presentation_failures = unname(counts["presentation"]),
      stringsAsFactors = FALSE
    ),
    failures = if (length(failures)) {
      do.call(rbind, failures)
    } else {
      data.frame(id = character(), relation = character(), error = character(),
                 stringsAsFactors = FALSE)
    }
  )
}

compare_json_csv_labels <- function(states, json_path) {
  json <- jsonlite::fromJSON(json_path, simplifyVector = TRUE)
  csv_labels <- vapply(states, `[[`, character(1), "correct_decision")
  if (length(csv_labels) != nrow(json)) stop("CSV and JSON row counts differ.", call. = FALSE)
  agreement <- vapply(seq_along(csv_labels), function(i) {
    actions_equal(csv_labels[i], json$output[i])
  }, logical(1))
  data.frame(
    json_path = json_path, n = length(agreement),
    row_wise_label_agreement = mean(agreement),
    stringsAsFactors = FALSE
  )
}

make_prompt_examples <- function(states, n = 2) {
  permutation <- c(c = "d", d = "h", h = "s", s = "c")
  selected <- utils::head(states, n)
  lapply(selected, function(state) {
    list(
      id = state$id,
      original = render_prompt(state),
      suit_permutation = render_prompt(transform_suits(state, permutation)),
      chip_scaling = render_prompt(transform_chips(state, 2)),
      json = render_prompt(transform_presentation(state, "json", rev(names(public_state(state)))))
    )
  })
}

write_csv_return <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(x, path, row.names = FALSE, na = "")
  path
}

write_json_return <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  jsonlite::write_json(x, path, auto_unbox = TRUE, pretty = TRUE, na = "null")
  path
}
