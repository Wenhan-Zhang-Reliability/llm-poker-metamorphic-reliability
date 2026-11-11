ablation_add_metrics <- function(results) {
  results <- add_main_reliability_metrics(results)
  results$parse_failure <- as.numeric(results$parse_status != "ok")
  results
}

load_prompt_ablation_results <- function(condition, model_ids = prompt_ablation_models(condition),
                                         require_complete = TRUE, mode = c("full", "calibration")) {
  condition <- match.arg(condition, prompt_ablation_conditions())
  mode <- match.arg(mode)
  matrix <- build_prompt_ablation_matrix(model_ids, condition)
  matrix <- prompt_ablation_mode_matrix(matrix, mode)
  results <- list()
  audits <- list()
  details <- list()
  for (model_id in model_ids) {
    planned <- matrix[matrix$model_id == model_id, , drop = FALSE]
    model_dir <- prompt_ablation_model_dir(condition, model_id)
    checkpoint <- file.path(model_dir, "checkpoint.jsonl")
    detail <- hosted_smoke_details(checkpoint)
    detail <- detail[detail$request_id %in% planned$request_id, , drop = FALSE]
    audit <- prompt_ablation_audit(planned, detail)
    if (require_complete && (audit$missing > 0L || isTRUE(audit$routing_mismatches > 0L) ||
                             isTRUE(audit$generation_mismatches > 0L))) {
      stop(condition, "/", model_id, " is incomplete or failed routing/generation audit.", call. = FALSE)
    }
    completed <- planned[planned$request_id %in% detail$request_id[detail$status == "completed"], , drop = FALSE]
    result <- if (nrow(completed)) checkpoint_to_pilot_results(checkpoint, completed) else data.frame()
    results[[model_id]] <- result
    audits[[model_id]] <- audit
    details[[model_id]] <- detail
  }
  results <- Filter(nrow, results)
  list(
    results = if (length(results)) ablation_add_metrics(do.call(rbind, results)) else data.frame(),
    audit = do.call(rbind, audits), details = bind_main_details(details)
  )
}

ablation_paired_data <- function(baseline, treatment, metric, model_id, representation = NULL) {
  baseline <- ablation_add_metrics(baseline)
  treatment <- ablation_add_metrics(treatment)
  baseline <- baseline[baseline$model_id == model_id, , drop = FALSE]
  treatment <- treatment[treatment$model_id == model_id, , drop = FALSE]
  if (!is.null(representation)) {
    baseline <- baseline[baseline$representation %in% representation, , drop = FALSE]
    treatment <- treatment[treatment$representation %in% representation, , drop = FALSE]
  }
  pair_columns <- c("state_id", "representation", "repeat_index")
  columns <- c(pair_columns, metric)
  first <- baseline[columns]
  second <- treatment[columns]
  names(first)[names(first) == metric] <- "baseline"
  names(second)[names(second) == metric] <- "treatment"
  key <- do.call(paste, c(first[pair_columns], sep = "\r"))
  if (anyDuplicated(key)) stop("Baseline ablation pairs must be unique.", call. = FALSE)
  key <- do.call(paste, c(second[pair_columns], sep = "\r"))
  if (anyDuplicated(key)) stop("Treatment ablation pairs must be unique.", call. = FALSE)
  paired <- merge(first, second, by = pair_columns, all = FALSE)
  paired <- paired[is.finite(paired$baseline) & is.finite(paired$treatment), , drop = FALSE]
  if (!nrow(paired)) stop("No finite ablation pairs for ", model_id, ".", call. = FALSE)
  paired$delta <- paired$treatment - paired$baseline
  paired
}

ablation_cluster_bootstrap <- function(baseline, treatment, metric, model_id, representation = NULL,
                                       n_boot = 2000L, seed = 20261103L, conf_level = 0.95,
                                       strata_var = NULL) {
  paired <- ablation_paired_data(baseline, treatment, metric, model_id, representation)
  states <- unique(paired$state_id)
  rows_by_state <- split(seq_len(nrow(paired)), paired$state_id)
  if (!is.null(strata_var)) {
    state_strata <- unique(baseline[c("state_id", strata_var)])
    if (anyDuplicated(state_strata$state_id)) stop("Bootstrap strata must be unique by state.", call. = FALSE)
    strata <- state_strata[[strata_var]][match(states, state_strata$state_id)]
  }
  strata_groups <- if (is.null(strata_var)) NULL else suppressWarnings(split(states, strata))
  set.seed(seed)
  boot <- numeric(n_boot)
  for (b in seq_len(n_boot)) {
    if (is.null(strata_var)) {
      draw <- states[sample.int(length(states), length(states), replace = TRUE)]
    } else {
      draw <- unlist(lapply(strata_groups, function(x) x[sample.int(length(x), length(x), replace = TRUE)]),
                       use.names = FALSE)
    }
    indices <- unlist(rows_by_state[draw], use.names = FALSE)
    boot[b] <- mean(paired$delta[indices])
  }
  probability <- function(x) (sum(x) + 1) / (n_boot + 1L)
  alpha <- (1 - conf_level) / 2
  data.frame(
    model_id = model_id, representation = if (is.null(representation)) "pooled" else paste(representation, collapse = "+"),
    metric = metric, n_pairs = nrow(paired), n_states = length(states),
    baseline = mean(paired$baseline), treatment = mean(paired$treatment),
    estimate = mean(paired$delta), bootstrap_se = stats::sd(boot),
    ci_lower = unname(stats::quantile(boot, alpha)),
    ci_upper = unname(stats::quantile(boot, 1 - alpha)),
    p_value = min(1, 2 * min(probability(boot <= 0), probability(boot >= 0))),
    n_boot = n_boot, conf_level = conf_level, direction = "treatment_minus_baseline",
    stringsAsFactors = FALSE
  )
}

ablation_model_contrasts <- function(baseline, treatment, metric, models,
                                     representation = NULL, n_boot = 2000L, seed = 20261103L,
                                     strata_var = NULL) {
  chunks <- lapply(seq_along(models), function(i) {
    ablation_cluster_bootstrap(baseline, treatment, metric, models[i], representation,
                               n_boot = n_boot, seed = seed + i - 1L, strata_var = strata_var)
  })
  out <- do.call(rbind, chunks)
  out$p_holm <- stats::p.adjust(out$p_value, method = "holm")
  rownames(out) <- NULL
  out
}

ablation_repeat_summary <- function(results) {
  repeats <- main_repeat_agreement(results)
  groups <- split(seq_len(nrow(repeats)), do.call(paste, c(repeats[c("model_id", "representation")], sep = "\r")))
  chunks <- lapply(groups, function(indices) {
    x <- repeats[indices, , drop = FALSE]
    data.frame(model_id = x$model_id[1L], representation = x$representation[1L], n_pairs = nrow(x),
               repeat_all_case = mean(x$repeat_all_case),
               repeat_conditional = mean(x$repeat_conditional, na.rm = TRUE), stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, chunks)
  rownames(out) <- NULL
  out
}
