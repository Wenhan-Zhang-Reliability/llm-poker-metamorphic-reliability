main_failure_glm <- function(rows) {
  data <- rows
  data$model_id <- factor(data$model_id)
  data$representation <- factor(data$representation, levels = c("suits", "chips"))
  data$evaluation_at <- factor(data$evaluation_at)
  data$state_id <- factor(data$state_id)
  warnings <- character()
  fit <- withCallingHandlers(
    stats::glm(mr_failure ~ model_id + representation + evaluation_at + legal_action_count,
               data = data, family = stats::binomial()),
    warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  response_id <- paste(data$state_id, data$model_id, data$repeat_index, sep = ":")
  robust_vcov <- cluster_robust_vcov(fit, response_id)
  coefficients <- summary(fit)$coefficients
  robust_se <- sqrt(diag(robust_vcov))
  coefficients[, "Std. Error"] <- robust_se
  coefficients[, "z value"] <- coefficients[, "Estimate"] / robust_se
  coefficients[, "Pr(>|z|)"] <- 2 * stats::pnorm(abs(coefficients[, "z value"]), lower.tail = FALSE)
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
  effects$n_responses <- length(unique(response_id))
  effects$singular <- FALSE
  effects$state_intercept_variance <- NA_real_
  effects$warnings <- paste(unique(warnings), collapse = " | ")
  effects$formula <- "mr_failure ~ model_id + representation + evaluation_at + legal_action_count"
  effects
}

main_failure_glmm_bootstrap <- function(rows, n_boot = 500L, seed = 20261111L,
                                         strata_var = "evaluation_at") {
  initial <- main_failure_glm(rows)
  rows$response_id <- paste(rows$state_id, rows$model_id, rows$repeat_index, sep = ":")
  clusters <- unique(rows$response_id)
  rows_by_response <- split(seq_len(nrow(rows)), rows$response_id)
  response_strata <- unique(rows[c("response_id", strata_var)])
  if (anyDuplicated(response_strata$response_id)) stop("Bootstrap strata must be unique by original response.", call. = FALSE)
  strata_values <- response_strata[[strata_var]][match(clusters, response_strata$response_id)]
  strata_groups <- suppressWarnings(split(clusters, strata_values))
  boot <- matrix(NA_real_, n_boot, nrow(initial), dimnames = list(NULL, initial$term))
  set.seed(seed)
  for (b in seq_len(n_boot)) {
    draw <- unlist(lapply(strata_groups, function(x) x[sample.int(length(x), length(x), replace = TRUE)]),
                   use.names = FALSE)
    indices <- unlist(rows_by_response[draw], use.names = FALSE)
    fitted <- tryCatch(main_failure_glm(rows[indices, , drop = FALSE]), error = function(e) NULL)
    if (!is.null(fitted)) boot[b, ] <- fitted$estimate
    if (b %% 25L == 0L || b == n_boot) cat("GLMM bootstrap", b, "/", n_boot, "\n")
  }
  completed <- colSums(!is.na(boot))
  out <- initial[c("term", "estimate", "odds_ratio", "p_value", "n", "n_states",
                   "singular", "state_intercept_variance", "warnings", "formula")]
  out$n_responses <- length(clusters)
  out$bootstrap_se <- apply(boot, 2L, stats::sd, na.rm = TRUE)
  out$ci_lower <- apply(boot, 2L, stats::quantile, probs = 0.025, na.rm = TRUE, names = FALSE)
  out$ci_upper <- apply(boot, 2L, stats::quantile, probs = 0.975, na.rm = TRUE, names = FALSE)
  out$or_ci_lower <- exp(out$ci_lower)
  out$or_ci_upper <- exp(out$ci_upper)
  out$n_boot_successful <- completed
  out$n_boot <- n_boot
  out$conf_level <- 0.95
  out
}
