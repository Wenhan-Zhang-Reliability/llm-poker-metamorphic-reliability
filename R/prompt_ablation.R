prompt_ablation_conditions <- function() c("invariance-hint", "strict-output")

prompt_ablation_models <- function(condition) {
  condition <- match.arg(condition, prompt_ablation_conditions())
  if (condition == "invariance-hint") return(main_model_ids())
  c("qwen25-3b", "gemma2-2b", "k3.1-pro", "claude-haiku-5.5", "claude-sonnet-5.5")
}

prompt_ablation_instruction <- function(condition) {
  condition <- match.arg(condition, prompt_ablation_conditions())
  if (condition == "invariance-hint") {
    return(paste(
      "Suit relabeling and multiplying every chip amount by the same positive factor are representation-only changes that do not change the underlying decision.",
      "Give the strategically equivalent action; when chip amounts are scaled, adjust only the numerical amount of a bet or raise."
    ))
  }
  paste(
    "Output exactly one action from the available actions list and nothing else.",
    "Do not explain, compare alternatives, or list multiple actions."
  )
}

render_prompt_ablation <- function(base_prompt, condition) {
  condition <- match.arg(condition, prompt_ablation_conditions())
  if (length(base_prompt) != 1L || is.na(base_prompt) || !nzchar(base_prompt)) {
    stop("base_prompt must be one non-empty string.", call. = FALSE)
  }
  marker <- "Your optimal action is:"
  locations <- gregexpr(marker, base_prompt, fixed = TRUE)[[1L]]
  if (length(locations) != 1L || locations[1L] < 0L) {
    stop("Native prompt must contain exactly one final-action marker.", call. = FALSE)
  }
  location <- locations[1L]
  before <- substr(base_prompt, 1L, location - 1L)
  after <- substr(base_prompt, location + nchar(marker), nchar(base_prompt))
  paste0(before, prompt_ablation_instruction(condition), "\n\n", marker, after)
}

main_model_ablation_baseline <- function(model_ids) {
  native <- read.csv("data/experiment/native_matrix.csv", stringsAsFactors = FALSE)
  hosted <- read.csv("data/experiment/main_native_hosted_matrix.csv", stringsAsFactors = FALSE)
  pro <- read.csv("data/experiment/main_native_deepseek_pro_matrix.csv", stringsAsFactors = FALSE)
  chunks <- lapply(model_ids, function(model_id) {
    source <- if (model_id %in% c("qwen25-3b", "gemma2-2b", "deepseek-flash")) {
      native
    } else if (model_id == "deepseek-v4-pro") {
      pro
    } else {
      hosted
    }
    rows <- source[source$model_id == model_id, , drop = FALSE]
    if (nrow(rows) != 3600L) stop(model_id, " baseline must contain 3600 rows.", call. = FALSE)
    rows
  })
  matrix <- do.call(rbind, chunks)
  rownames(matrix) <- NULL
  matrix
}

build_prompt_ablation_matrix <- function(model_ids, condition) {
  condition <- match.arg(condition, prompt_ablation_conditions())
  allowed <- prompt_ablation_models(condition)
  if (!length(model_ids) || anyDuplicated(model_ids) || any(!model_ids %in% allowed)) {
    stop("Invalid or duplicate models for ", condition, ".", call. = FALSE)
  }
  matrix <- main_model_ablation_baseline(model_ids)
  matrix$request_id <- sub("::native-", paste0("::native-", condition, "-"),
                           matrix$request_id, fixed = TRUE)
  matrix$prompt_family <- paste0("pokerbench-native-", condition)
  matrix$prompt <- vapply(matrix$prompt, render_prompt_ablation, character(1), condition = condition)
  validate_pilot_matrix(matrix, expected_rows = 3600L * length(model_ids))
  matrix
}

prompt_ablation_mode_matrix <- function(matrix, mode = c("full", "smoke", "calibration")) {
  mode <- match.arg(mode)
  if (mode == "full") return(matrix)
  if (mode == "smoke") {
    ids <- c("preflop-0003", "postflop-0001")
    rows <- matrix[matrix$state_id %in% ids & matrix$repeat_index == 1L, , drop = FALSE]
    if (nrow(rows) != 6L * length(unique(matrix$model_id))) {
      stop("Smoke matrix must contain six requests per model.", call. = FALSE)
    }
    return(rows)
  }
  calibration <- readRDS("data/experiment/main_calibration_states.rds")
  ids <- vapply(calibration$states, function(state) state$id, character(1))
  rows <- matrix[matrix$state_id %in% ids, , drop = FALSE]
  if (nrow(rows) != 360L * length(unique(matrix$model_id))) {
    stop("Calibration matrix must contain 360 requests per model.", call. = FALSE)
  }
  rows
}

prompt_ablation_model_dir <- function(condition, model_id, smoke = FALSE) {
  root <- if (smoke) "data/derived/ablation_smoke" else "data/derived/ablation"
  file.path(root, condition, model_id)
}

prompt_ablation_audit <- function(matrix, details) {
  chunks <- lapply(unique(matrix$model_id), function(model_id) {
    planned <- matrix[matrix$model_id == model_id, , drop = FALSE]
    x <- details[details$model_id == model_id & details$request_id %in% planned$request_id, , drop = FALSE]
    completed <- x$request_id[x$status == "completed"]
    api <- model_id %in% c(names(hosted_api_models()), "deepseek-flash", "deepseek-v4-pro")
    routing <- if (api) nrow(main_model_mismatches(x)) else NA_integer_
    generation <- if (model_id %in% names(hosted_api_models())) {
      value <- sum(is.na(x$max_tokens) | x$max_tokens != 8192L)
      if (model_id %in% c("kimi-for-coding", "k3.1-pro")) {
        value <- value + sum(is.na(x$thinking_effort) | x$thinking_effort != "low")
      }
      value
    } else if (model_id %in% c("deepseek-flash", "deepseek-v4-pro")) {
      sum(is.na(x$max_tokens) | x$max_tokens != 32L |
          is.na(x$thinking_type) | x$thinking_type != "disabled")
    } else {
      NA_integer_
    }
    data.frame(
      model_id = model_id, planned = nrow(planned), completed = length(completed),
      missing = nrow(planned) - length(completed), parse_failures = sum(x$parse_status != "ok"),
      truncated = sum(!is.na(x$finish_reason) & x$finish_reason == "length"),
      empty = sum(is.na(x$response_text) | !nzchar(x$response_text)),
      routing_mismatches = routing, generation_mismatches = generation,
      prompt_tokens = sum(x$prompt_tokens, na.rm = TRUE),
      completion_tokens = sum(x$completion_tokens, na.rm = TRUE),
      reported_cost = if (all(is.na(x$cost))) NA_real_ else sum(x$cost, na.rm = TRUE),
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, chunks)
  rownames(out) <- NULL
  out
}
