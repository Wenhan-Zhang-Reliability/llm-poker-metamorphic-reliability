revision_strict_new_models <- function() {
  c("deepseek-flash", "deepseek-v4-pro", "kimi-for-coding", "gpt-6-luna", "gpt-6-sol")
}

revision_phase2_cost_gate <- function(usage) {
  scale <- usage$projected_full_calls / usage$n_calls
  cached <- usage$cached_tokens * scale
  fresh <- usage$projected_full_prompt_tokens - cached
  completion <- usage$projected_full_completion_tokens
  cost <- rep(NA_real_, nrow(usage))
  cost[usage$model_id == "gpt-6-luna"] <-
    (fresh[usage$model_id == "gpt-6-luna"] * 0.015 +
       cached[usage$model_id == "gpt-6-luna"] * 0.0015 +
       completion[usage$model_id == "gpt-6-luna"] * 0.075) / 1e6
  cost[usage$model_id == "gpt-6-sol"] <-
    (fresh[usage$model_id == "gpt-6-sol"] * 0.3 +
       cached[usage$model_id == "gpt-6-sol"] * 0.03 +
       completion[usage$model_id == "gpt-6-sol"] * 1.5) / 1e6
  total <- sum(cost, na.rm = TRUE) + sum(usage$peak_usd * scale, na.rm = TRUE)
  data.frame(
    model_id = usage$model_id,
    calibration_calls = usage$n_calls,
    projected_full_calls = usage$projected_full_calls,
    projected_cost_usd = cost,
    off_peak_usd = usage$off_peak_usd * scale,
    peak_usd = usage$peak_usd * scale,
    cost_basis = ifelse(usage$model_id %in% c("gpt-6-luna", "gpt-6-sol"),
                        "OpenDesign Go published rates", "DeepSeek published rates or subscription"),
    projected_total_cost_usd = total,
    gate_pass = total <= 8,
    stringsAsFactors = FALSE
  )
}

revision_phase2_usage <- function(details, target_calls = 3600L) {
  usage <- main_usage_with_deepseek_cost(details, target_calls = target_calls)
  usage$opendesign_go_usd <- NA_real_
  for (i in seq_len(nrow(usage))) {
    fresh <- max(usage$prompt_tokens[i] - usage$cached_tokens[i], 0)
    if (usage$model_id[i] == "gpt-6-luna") {
      usage$opendesign_go_usd[i] <- (fresh * 0.015 + usage$cached_tokens[i] * 0.0015 +
                                       usage$completion_tokens[i] * 0.075) / 1e6
    } else if (usage$model_id[i] == "gpt-6-sol") {
      usage$opendesign_go_usd[i] <- (fresh * 0.3 + usage$cached_tokens[i] * 0.03 +
                                       usage$completion_tokens[i] * 1.5) / 1e6
    }
  }
  usage$estimated_cost_usd <- usage$opendesign_go_usd
  deepseek <- usage$model_id %in% c("deepseek-flash", "deepseek-v4-pro")
  usage$estimated_cost_usd[deepseek] <- usage$peak_usd[deepseek]
  usage
}

revision_strict_matrix <- function(models, mode = c("full", "calibration")) {
  mode <- match.arg(mode)
  matrix <- main_model_ablation_baseline(models)
  matrix$request_id <- sub("::native-", "::native-strict-output-", matrix$request_id, fixed = TRUE)
  matrix$prompt_family <- "pokerbench-native-strict-output"
  matrix$prompt <- vapply(matrix$prompt, render_prompt_ablation, character(1), condition = "strict-output")
  validate_pilot_matrix(matrix, expected_rows = 3600L * length(models))
  prompt_ablation_mode_matrix(matrix, mode)
}

revision_execute_matrix <- function(matrix, model, resume = FALSE, progress_every = 50L) {
  rows <- matrix[matrix$model_id == model, , drop = FALSE]
  dir <- prompt_ablation_model_dir("strict-output", model)
  checkpoint <- file.path(dir, "checkpoint.jsonl")
  if (model %in% c("qwen25-3b", "gemma2-2b")) {
    execute_pilot_llamacpp(rows, pilot_models(), checkpoint, resume = resume, progress_every = progress_every)
  } else if (model %in% c("deepseek-flash", "deepseek-v4-pro")) {
    execute_deepseek_pilot(rows, checkpoint, resume = resume, model_id = model,
                           max_tokens = 32L, thinking_type = "disabled", progress_every = progress_every)
  } else {
    execute_hosted_api(rows, checkpoint, resume = resume, progress_every = progress_every,
                       timeout_seconds = if (model == "k3.1-pro") 600 else 180)
  }
}

revision_calibration_audit <- function(matrix, details) {
  audit <- prompt_ablation_audit(matrix, details)
  usage <- main_usage_with_deepseek_cost(details)
  list(audit = audit, usage = usage)
}

revision_sensitivity_design <- function(seed = 20261220L) {
  sampled <- readRDS("data/experiment/formal_sampled_states.rds")
  states <- sampled$states
  frame <- data.frame(
    state_id = vapply(states, function(state) state$id, character(1)),
    evaluation_at = vapply(states, function(state) as.character(state$evaluation_at), character(1)),
    label_class = vapply(states, function(state) label_action_class(state$correct_decision), character(1)),
    stringsAsFactors = FALSE
  )
  frame$stratum <- paste(frame$evaluation_at, frame$label_class, sep = "\r")
  strata <- sort(unique(frame$stratum))
  indices <- lapply(strata, function(s) which(frame$stratum == s))
  sizes <- vapply(indices, length, integer(1))
  set.seed(as.integer(seed))
  quota <- balanced_quotas(120L, sizes)
  selected <- unlist(lapply(seq_along(indices), function(i) {
    candidates <- indices[[i]]
    candidates[sample.int(length(candidates), quota[i])]
  }), use.names = FALSE)
  selected <- sort(selected)
  design <- data.frame(
    stratum = strata,
    evaluation_at = vapply(strata, function(s) strsplit(s, "\r", fixed = TRUE)[[1]][1], character(1)),
    label_class = vapply(strata, function(s) strsplit(s, "\r", fixed = TRUE)[[1]][2], character(1)),
    available = sizes, target = quota,
    sampled = vapply(seq_along(indices), function(i) sum(selected %in% indices[[i]]), integer(1)),
    seed = as.integer(seed), stringsAsFactors = FALSE
  )
  list(states = states[selected], design = design)
}

revision_sensitivity_representation <- function(state, representation) {
  switch(representation,
    original = state,
    suits_swap = transform_suits(state, c(c = "s", s = "c", d = "h", h = "d")),
    suits_cycle3 = transform_suits(state, c(c = "h", h = "d", d = "c", s = "s")),
    chips_half = transform_chips(state, 0.5),
    chips_ten = transform_chips(state, 10),
    action_order_rev = transform_action_order(state),
    stop("Unknown sensitivity representation: ", representation, call. = FALSE)
  )
}

revision_sensitivity_transform_audit <- function(states) {
  representations <- c("suits_swap", "suits_cycle3", "chips_half", "chips_ten", "action_order_rev")
  chunks <- list()
  for (state in states) {
    for (representation in representations) {
      transformed <- revision_sensitivity_representation(state, representation)
      relation <- if (representation %in% c("chips_half", "chips_ten")) "chips" else {
        if (representation == "action_order_rev") "action_order" else "suits"
      }
      checks <- if (representation == "suits_swap") {
        mr_checks(state, transformed, "suits", c(c = "s", s = "c", d = "h", h = "d"))
      } else if (representation == "suits_cycle3") {
        mr_checks(state, transformed, "suits", c(c = "h", h = "d", d = "c", s = "s"))
      } else if (representation == "chips_half") {
        mr_checks(state, transformed, "chips", factor = 0.5)
      } else if (representation == "chips_ten") {
        mr_checks(state, transformed, "chips", factor = 10)
      } else {
        mr_checks(state, transformed, "action_order")
      }
      restored <- if (representation == "suits_swap") {
        transform_suits(transformed, invert_suit_permutation(c(c = "s", s = "c", d = "h", h = "d")))
      } else if (representation == "suits_cycle3") {
        transform_suits(transformed, invert_suit_permutation(c(c = "h", h = "d", d = "c", s = "s")))
      } else if (representation == "chips_half") {
        transform_chips(transformed, 2)
      } else if (representation == "chips_ten") {
        transform_chips(transformed, 0.1)
      } else {
        transform_action_order(transformed)
      }
      round_trip <- states_equal(state, restored, ignore_available_order = representation == "action_order_rev")
      chunks[[length(chunks) + 1L]] <- data.frame(
        state_id = state$id, representation = representation,
        oracle_pass = all(checks), round_trip_pass = round_trip,
        failed_checks = paste(names(checks)[!checks], collapse = "|"),
        stringsAsFactors = FALSE
      )
    }
  }
  do.call(rbind, chunks)
}

revision_sensitivity_matrix <- function(states, models) {
  representations <- c("original", "suits_swap", "suits_cycle3", "chips_half", "chips_ten", "action_order_rev")
  chunks <- list()
  for (state in states) {
    for (repeat_index in 1:2) {
      for (representation in representations) {
        transformed <- revision_sensitivity_representation(state, representation)
        relation <- if (representation %in% c("chips_half", "chips_ten")) "chips" else "identity"
        factor <- if (representation == "chips_half") 0.5 else if (representation == "chips_ten") 10 else 1
        rows <- expand.grid(model_id = models, stringsAsFactors = FALSE)
        chunks[[length(chunks) + 1L]] <- data.frame(
          request_id = sprintf("%s::sensitivity-%s::%s::r%02d", state$id, representation,
                               rows$model_id, repeat_index),
          state_id = state$id, model_id = rows$model_id, representation = representation,
          repeat_index = repeat_index,
          prompt = render_pokerbench_native_prompt(transformed),
          expected_label = transformed$correct_decision,
          available_moves = paste(transformed$available_moves, collapse = " | "),
          output_relation = relation, scale_factor = factor,
          suit_permutation = if (representation == "suits_swap") "c->s,s->c,d->h,h->d" else
            if (representation == "suits_cycle3") "c->h,h->d,d->c,s->s" else "",
          phase = state$phase, evaluation_at = as.character(state$evaluation_at),
          prompt_family = "pokerbench-native-sensitivity", stringsAsFactors = FALSE
        )
      }
    }
  }
  matrix <- do.call(rbind, chunks)
  rownames(matrix) <- NULL
  validate_pilot_matrix(matrix, expected_rows = length(states) * 12L * length(models))
  matrix
}

revision_sensitivity_summary <- function(results, n_boot = 10000L) {
  models <- unique(results$model_id)
  representations <- c("original", "suits_swap", "suits_cycle3", "chips_half", "chips_ten", "action_order_rev")
  chunks <- list()
  for (model in models) {
    for (representation in representations) {
      x <- results[results$model_id == model & results$representation == representation, , drop = FALSE]
      failure <- revision_failure_subset(results, model, representation)
      for (metric in c("label_agreement", "parse_failure", "mr_all_case", "mr_consistent",
                       "protocol_failure", "valid_action_flip")) {
        if (metric == "label_agreement") {
          rows <- x
          values <- as.numeric(x$label_agreement)
          na_rm <- FALSE
        } else if (metric == "parse_failure") {
          rows <- x
          values <- as.numeric(x$parse_status != "ok")
          na_rm <- FALSE
        } else {
          rows <- if (metric == "mr_consistent") failure[!is.na(failure$mr_consistent), , drop = FALSE] else failure
          values <- rows[[metric]]
          na_rm <- metric == "mr_consistent"
        }
        effect <- revision_boot_mean(values, rows$state_id, rows$evaluation_at,
                                     n_boot = n_boot, seed = 20261220L + length(chunks), na_rm = na_rm)
        chunks[[length(chunks) + 1L]] <- data.frame(
          model_id = model, representation = representation, metric = metric,
          n = nrow(x), n_transformed = nrow(failure),
          n_valid_pairs = sum(!is.na(failure$mr_consistent)),
          estimate = effect["estimate"], ci_lower = effect["ci_lower"], ci_upper = effect["ci_upper"],
          bootstrap_se = effect["bootstrap_se"], n_boot = n_boot, stringsAsFactors = FALSE
        )
      }
    }
  }
  do.call(rbind, chunks)
}

revision_sensitivity_contrasts <- function(results, n_boot = 10000L) {
  results <- add_main_reliability_metrics(results)
  results$parse_failure <- as.numeric(results$parse_status != "ok")
  representations <- c("suits_swap", "suits_cycle3", "chips_half", "chips_ten", "action_order_rev")
  metrics <- c("label_agreement", "parse_failure", "mr_all_case", "mr_consistent",
               "protocol_failure", "valid_action_flip")
  chunks <- list()
  append_effect <- function(model, comparison, metric, a, b, states, strata, n_a, n_b) {
    effect <- revision_interval(a, b, states, strata, n_boot = n_boot,
                                seed = 20261220L + length(chunks),
                                mode = if (metric == "mr_consistent") "common" else "all", m = 5L)
    chunks[[length(chunks) + 1L]] <<- data.frame(
      model_id = model, comparison = comparison, metric = metric,
      n_a = n_a, n_b = n_b, estimate = effect["estimate"],
      ci_lower = effect["ci_lower"], ci_upper = effect["ci_upper"],
      sidak_lower = effect["sidak_lower"], sidak_upper = effect["sidak_upper"],
      bootstrap_se = effect["bootstrap_se"], p_value = effect["p_value"], stringsAsFactors = FALSE
    )
  }
  for (model in unique(results$model_id)) {
    model_results <- results[results$model_id == model, , drop = FALSE]
    original_repeat <- main_repeat_failure_rows(model_results[model_results$representation == "original", , drop = FALSE])
    for (representation in representations) {
      a <- model_results[model_results$representation == representation, , drop = FALSE]
      b <- model_results[model_results$representation == "original", , drop = FALSE]
      for (metric in metrics) {
        if (metric %in% c("mr_all_case", "mr_consistent")) {
          baseline_rows <- main_mr_repeat_baseline_rows(model_results)
          x <- baseline_rows[baseline_rows$representation == representation, , drop = FALSE]
          value_name <- if (metric == "mr_all_case") "delta_all" else "delta_conditional"
          append_effect(model, paste0(representation, "-original-repeat"), metric,
                        x[[value_name]], numeric(nrow(x)), x$state_id, x$evaluation_at,
                        nrow(x), nrow(original_repeat))
          next
        }
        if (metric %in% c("protocol_failure", "valid_action_flip")) {
          aa <- revision_failure_subset(model_results, model, representation)
          first <- aa[c("state_id", "evaluation_at", metric)]
          second <- original_repeat[c("state_id", metric)]
          names(first)[names(first) == metric] <- "a"
          names(second)[names(second) == metric] <- "b"
          data <- merge(first, second, by = "state_id")
          append_effect(model, paste0(representation, "-original-repeat"), metric,
                        data$a, data$b, data$state_id, data$evaluation_at,
                        nrow(aa), nrow(original_repeat))
          next
        }
        keys <- c("state_id", "repeat_index")
        first <- a[c(keys, "evaluation_at", metric)]
        second <- b[c(keys, metric)]
        names(first)[names(first) == metric] <- "a"
        names(second)[names(second) == metric] <- "b"
        data <- merge(first, second, by = keys)
        append_effect(model, paste0(representation, "-original"), metric,
                      data$a, data$b, data$state_id, data$evaluation_at, nrow(a), nrow(b))
      }
    }
    for (comparison in c("suits_swap-suits_cycle3", "chips_half-chips_ten", "action_order_rev-suits_swap")) {
      reps <- strsplit(comparison, "-", fixed = TRUE)[[1]]
      a <- model_results[model_results$representation == reps[1L], , drop = FALSE]
      b <- model_results[model_results$representation == reps[2L], , drop = FALSE]
      for (metric in metrics) {
        keys <- c("state_id", "repeat_index")
        if (metric %in% c("protocol_failure", "valid_action_flip")) {
          aa <- revision_failure_subset(model_results, model, reps[1L])
          bb <- revision_failure_subset(model_results, model, reps[2L])
          first <- aa[c(keys, "evaluation_at", metric)]
          second <- bb[c(keys, metric)]
        } else {
          first <- a[c(keys, "evaluation_at", metric)]
          second <- b[c(keys, metric)]
        }
        names(first)[names(first) == metric] <- "a"
        names(second)[names(second) == metric] <- "b"
        data <- merge(first, second, by = keys)
        append_effect(model, comparison, metric, data$a, data$b, data$state_id,
                      data$evaluation_at, nrow(a), nrow(b))
      }
    }
  }
  out <- do.call(rbind, chunks)
  out$p_holm <- stats::ave(out$p_value, out$comparison, out$metric,
                            FUN = function(p) stats::p.adjust(p, "holm"))
  out
}
