label_action_class <- function(action) {
  type <- action_parts(action)$type
  if (type %in% c("bet", "raise")) return("bet-or-raise")
  if (type %in% c("fold", "call", "check")) return(type)
  type
}

evaluation_levels <- function(phase, values) {
  preferred <- if (identical(phase, "preflop")) "Preflop" else c("Flop", "Turn", "River")
  c(intersect(preferred, values), sort(setdiff(values, preferred)))
}

balanced_quotas <- function(n, sizes) {
  k <- length(sizes)
  if (k == 0L) return(integer())
  n <- min(as.integer(n), sum(sizes))
  quota <- rep.int(n %/% k, k)
  remainder <- n %% k
  if (remainder > 0L) quota[seq_len(remainder)] <- quota[seq_len(remainder)] + 1L
  quota <- pmin(quota, sizes)
  remaining <- n - sum(quota)
  while (remaining > 0L && any(quota < sizes)) {
    for (i in seq_len(k)) {
      if (remaining == 0L) break
      if (quota[i] < sizes[i]) {
        quota[i] <- quota[i] + 1L
        remaining <- remaining - 1L
      }
    }
  }
  quota
}

sample_phase_states <- function(states, n, phase) {
  empty_design <- data.frame(
    phase = character(), evaluation_at = character(), label_class = character(),
    available = integer(), target = integer(), sampled = integer(),
    stringsAsFactors = FALSE
  )
  if (!length(states)) {
    return(list(states = list(), design = empty_design))
  }
  evaluations <- vapply(states, function(state) as.character(state$evaluation_at), character(1))
  classes <- vapply(states, function(state) label_action_class(state$correct_decision), character(1))
  class_order <- c("fold", "call", "check", "bet-or-raise")
  class_levels <- c(intersect(class_order, classes), sort(setdiff(classes, class_order)))
  evaluation_order <- evaluation_levels(phase, evaluations)
  strata <- character()
  for (evaluation in evaluation_order) {
    for (class in class_levels) {
      if (any(evaluations == evaluation & classes == class)) {
        strata <- c(strata, paste(evaluation, class, sep = "\r"))
      }
    }
  }
  indices <- lapply(strata, function(stratum) {
    parts <- strsplit(stratum, "\r", fixed = TRUE)[[1]]
    which(evaluations == parts[1] & classes == parts[2])
  })
  sizes <- vapply(indices, length, integer(1))
  quota <- balanced_quotas(n, sizes)
  selected <- unlist(lapply(seq_along(indices), function(i) {
    candidates <- indices[[i]]
    candidates[sample.int(length(candidates), quota[i])]
  }), use.names = FALSE)
  selected <- sort(selected)
  design <- data.frame(
    phase = rep.int(phase, length(strata)),
    evaluation_at = vapply(strata, function(x) strsplit(x, "\r", fixed = TRUE)[[1]][1], character(1)),
    label_class = vapply(strata, function(x) strsplit(x, "\r", fixed = TRUE)[[1]][2], character(1)),
    available = sizes,
    target = quota,
    sampled = vapply(seq_along(indices), function(i) {
      sum(selected %in% indices[[i]])
    }, integer(1)),
    stringsAsFactors = FALSE
  )
  rownames(design) <- NULL
  list(states = states[selected], design = design)
}

pilot_sample_states <- function(preflop_states, postflop_states,
                                n_preflop = 50L, n_postflop = 150L,
                                seed = 20261020L) {
  if (!is.list(preflop_states) || !is.list(postflop_states)) {
    stop("State inputs must be lists.", call. = FALSE)
  }
  n_preflop <- as.integer(n_preflop)
  n_postflop <- as.integer(n_postflop)
  if (any(is.na(c(n_preflop, n_postflop))) || n_preflop < 0L || n_postflop < 0L) {
    stop("Sample sizes must be non-negative integers.", call. = FALSE)
  }
  set.seed(as.integer(seed))
  preflop <- sample_phase_states(preflop_states, n_preflop, "preflop")
  postflop <- sample_phase_states(postflop_states, n_postflop, "postflop")
  design <- rbind(preflop$design, postflop$design)
  rownames(design) <- NULL
  list(
    states = c(preflop$states, postflop$states),
    preflop = preflop$states,
    postflop = postflop$states,
    design = design,
    seed = as.integer(seed),
    n_requested = c(preflop = n_preflop, postflop = n_postflop)
  )
}

pilot_representation <- function(state, representation) {
  permutation <- c(c = "d", d = "h", h = "s", s = "c")
  base <- state
  base$presentation <- list(format = "text", field_order = NULL)
  switch(representation,
    original = base,
    suits = transform_suits(base, permutation),
    chips = transform_chips(base, 2),
    json = transform_presentation(base, "json", rev(names(public_state(base)))),
    stop("Unknown representation: ", representation, call. = FALSE)
  )
}

build_pilot_matrix <- function(states, models = pilot_models(), repeats = 2L) {
  if (!is.list(states) || !length(states)) stop("states must be a non-empty list.", call. = FALSE)
  repeats <- as.integer(repeats)
  if (length(repeats) != 1L || is.na(repeats) || repeats < 1L) {
    stop("repeats must be a positive integer.", call. = FALSE)
  }
  model_ids <- if (is.data.frame(models)) as.character(models$model_id) else as.character(models)
  if (!length(model_ids) || anyNA(model_ids) || any(!nzchar(model_ids))) {
    stop("models must contain at least one model id.", call. = FALSE)
  }
  if (anyDuplicated(model_ids)) stop("model ids must be unique.", call. = FALSE)
  state_ids <- vapply(states, function(state) state$id, character(1))
  if (anyDuplicated(state_ids)) stop("state ids must be unique.", call. = FALSE)
  representations <- c("original", "suits", "chips", "json")
  permutation_label <- "c->d,d->h,h->s,s->c"
  chunks <- vector("list", length(states) * length(representations))
  chunk_index <- 0L
  for (state in states) {
    for (representation in representations) {
      transformed <- pilot_representation(state, representation)
      relation <- if (representation == "chips") "chips" else "identity"
      scale_factor <- if (representation == "chips") 2 else 1
      chunk_index <- chunk_index + 1L
      rows <- expand.grid(model_id = model_ids, repeat_index = seq_len(repeats),
                          stringsAsFactors = FALSE)
      chunks[[chunk_index]] <- data.frame(
        request_id = sprintf("%s::%s::%s::r%02d", state$id, representation,
                             rows$model_id, rows$repeat_index),
        state_id = rep.int(state$id, nrow(rows)),
        model_id = rows$model_id,
        representation = rep.int(representation, nrow(rows)),
        repeat_index = rows$repeat_index,
        prompt = rep.int(render_prompt(transformed), nrow(rows)),
        expected_label = rep.int(transformed$correct_decision, nrow(rows)),
        available_moves = rep.int(paste(transformed$available_moves, collapse = " | "), nrow(rows)),
        output_relation = rep.int(relation, nrow(rows)),
        scale_factor = rep.int(scale_factor, nrow(rows)),
        suit_permutation = rep.int(if (representation == "suits") permutation_label else "",
                                   nrow(rows)),
        phase = rep.int(state$phase, nrow(rows)),
        evaluation_at = rep.int(as.character(state$evaluation_at), nrow(rows)),
        stringsAsFactors = FALSE
      )
    }
  }
  pilot_matrix <- do.call(rbind, chunks)
  rownames(pilot_matrix) <- NULL
  pilot_matrix
}
