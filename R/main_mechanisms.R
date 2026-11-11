mechanism_action_class <- function(actions) {
  vapply(actions, function(action) {
    if (length(action) != 1L || is.na(action) || !nzchar(action)) return(NA_character_)
    type <- action_parts(action)$type
    if (type %in% c("bet", "raise")) return("bet_or_raise")
    type
  }, character(1), USE.NAMES = FALSE)
}

main_action_distribution <- function(results) {
  original <- results[results$representation == "original", , drop = FALSE]
  model <- original[original$parse_status == "ok", , drop = FALSE]
  model_rows <- data.frame(
    model_id = model$model_id, phase = model$phase, evaluation_at = model$evaluation_at,
    source = "model", action_class = mechanism_action_class(model$parsed_action),
    stringsAsFactors = FALSE
  )
  label_rows <- data.frame(
    model_id = original$model_id, phase = original$phase, evaluation_at = original$evaluation_at,
    source = "pokerbench_label", action_class = mechanism_action_class(original$expected_label),
    stringsAsFactors = FALSE
  )
  rows <- rbind(model_rows, label_rows)
  classes <- c("fold", "call", "check", "bet_or_raise", "allin")
  grouping <- c("model_id", "phase", "evaluation_at", "source")
  groups <- split(seq_len(nrow(rows)), do.call(paste, c(rows[grouping], sep = "\r")), drop = TRUE)
  chunks <- lapply(groups, function(indices) {
    x <- rows[indices, , drop = FALSE]
    counts <- table(factor(x$action_class, levels = classes))
    proportions <- as.numeric(counts) / nrow(x)
    entropy <- -sum(proportions[proportions > 0] * log(proportions[proportions > 0]))
    data.frame(
      model_id = x$model_id[1L], phase = x$phase[1L], evaluation_at = x$evaluation_at[1L],
      source = x$source[1L], action_class = classes, n = as.integer(counts),
      n_total = nrow(x), proportion = proportions, shannon_entropy = entropy,
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, chunks)
  rownames(out) <- NULL
  out
}

main_mr_failure_rows <- function(results) {
  results <- add_main_reliability_metrics(results)
  transformed <- results[results$representation != "original", , drop = FALSE]
  original <- results[results$representation == "original", , drop = FALSE]
  key <- do.call(paste, c(original[c("state_id", "model_id", "repeat_index")], sep = "\r"))
  if (anyDuplicated(key)) stop("Original mechanism rows must be unique within state/model/repeat.", call. = FALSE)
  transformed_key <- do.call(paste, c(transformed[c("state_id", "model_id", "repeat_index")], sep = "\r"))
  original_index <- match(transformed_key, key)
  if (anyNA(original_index)) stop("Every transformed row needs an original counterpart.", call. = FALSE)
  transformed$original_parse_status <- original$parse_status[original_index]
  transformed$original_action <- original$parsed_action[original_index]
  transformed$legal_action_count <- vapply(transformed$available_moves, function(x) {
    length(split_available_moves(x))
  }, integer(1), USE.NAMES = FALSE)
  transformed$protocol_failure <- as.numeric(transformed$original_parse_status != "ok" |
                                              transformed$parse_status != "ok")
  transformed$valid_action_flip <- as.numeric(transformed$protocol_failure == 0L &
                                               transformed$mr_all_case == 0L)
  transformed$mr_failure <- 1L - transformed$mr_all_case
  transformed$failed <- transformed$mr_failure
  if (anyNA(transformed$failed) ||
      any(transformed$failed != transformed$protocol_failure + transformed$valid_action_flip)) {
    stop("MR failure decomposition is not exhaustive and mutually exclusive.", call. = FALSE)
  }
  transformed
}

main_repeat_failure_rows <- function(results) {
  grouping <- c("state_id", "model_id", "representation")
  groups <- split(seq_len(nrow(results)), do.call(paste, c(results[grouping], sep = "\r")), drop = TRUE)
  chunks <- lapply(groups, function(indices) {
    x <- results[indices, , drop = FALSE]
    if (nrow(x) != 2L || !setequal(x$repeat_index, c(1L, 2L))) {
      stop("Each mechanism repeat group needs exactly repeats 1 and 2.", call. = FALSE)
    }
    first <- x[x$repeat_index == 1L, , drop = FALSE]
    second <- x[x$repeat_index == 2L, , drop = FALSE]
    valid <- first$parse_status == "ok" && second$parse_status == "ok"
    protocol <- !valid
    flip <- valid && !actions_equal(first$parsed_action, second$parsed_action)
    data.frame(
      state_id = first$state_id, model_id = first$model_id, representation = first$representation,
      phase = first$phase, evaluation_at = first$evaluation_at,
      legal_action_count = length(split_available_moves(first$available_moves)),
      protocol_failure = as.numeric(protocol), valid_action_flip = as.numeric(flip),
      failed = as.numeric(protocol || flip), stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, chunks)
  rownames(out) <- NULL
  out
}

main_failure_summary <- function(rows, group_vars = "model_id") {
  groups <- split(seq_len(nrow(rows)), do.call(paste, c(rows[group_vars], sep = "\r")), drop = TRUE)
  chunks <- lapply(groups, function(indices) {
    x <- rows[indices, , drop = FALSE]
    failures <- sum(x$failed)
    out <- x[1L, group_vars, drop = FALSE]
    out$n <- nrow(x)
    out$n_states <- length(unique(x$state_id))
    out$n_failures <- failures
    out$failure_rate <- mean(x$failed)
    out$protocol_failure_rate <- mean(x$protocol_failure)
    out$valid_action_flip_rate <- mean(x$valid_action_flip)
    out$protocol_share_of_failures <- if (failures) sum(x$protocol_failure) / failures else NA_real_
    out$valid_flip_share_of_failures <- if (failures) sum(x$valid_action_flip) / failures else NA_real_
    out
  })
  out <- do.call(rbind, chunks)
  rownames(out) <- NULL
  out
}

main_failure_glmm <- function(rows, max_eval = 100000L) {
  data <- rows
  data$model_id <- factor(data$model_id)
  data$representation <- factor(data$representation, levels = c("suits", "chips"))
  data$evaluation_at <- factor(data$evaluation_at)
  data$state_id <- factor(data$state_id)
  warnings <- character()
  fit <- withCallingHandlers(
    lme4::glmer(
      mr_failure ~ model_id + representation + evaluation_at + legal_action_count + (1 | state_id),
      data = data, family = stats::binomial(),
      control = lme4::glmerControl(optimizer = "bobyqa", optCtrl = list(maxfun = max_eval))
    ),
    warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  coefficients <- summary(fit)$coefficients
  effects <- data.frame(
    term = rownames(coefficients), estimate = coefficients[, "Estimate"],
    se = coefficients[, "Std. Error"], z = coefficients[, "z value"],
    p_value = coefficients[, "Pr(>|z|)"], stringsAsFactors = FALSE
  )
  effects$odds_ratio <- exp(effects$estimate)
  effects$or_ci_lower <- exp(effects$estimate - stats::qnorm(0.975) * effects$se)
  effects$or_ci_upper <- exp(effects$estimate + stats::qnorm(0.975) * effects$se)
  effects$n <- nrow(data)
  effects$n_states <- length(unique(data$state_id))
  effects$singular <- lme4::isSingular(fit)
  effects$state_intercept_variance <- as.numeric(lme4::VarCorr(fit)$state_id[1L, 1L])
  effects$warnings <- paste(unique(warnings), collapse = " | ")
  effects$formula <- "mr_failure ~ model_id + representation + evaluation_at + legal_action_count + (1 | state_id)"
  effects
}
