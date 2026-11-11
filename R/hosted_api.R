hosted_api_models <- function() {
  kimi_options <- list(
    max_tokens = 8192L,
    thinking = list(type = "enabled", effort = "low")
  )
  list(
    "kimi-for-coding" = list(
      model_id = "kimi-for-coding", provider = "kimi-code",
      base_url = "https://api.kimi.com/coding/v1", key_env = "KIMI_CODE_API_KEY",
      request_options = kimi_options
    ),
    "k3.1-pro" = list(
      model_id = "k3.1-pro", provider = "kimi-code",
      base_url = "https://api.kimi.com/coding/v1", key_env = "KIMI_CODE_API_KEY",
      request_options = kimi_options
    ),
    "gpt-6-luna" = list(
      model_id = "gpt-6-luna", provider = "open-design",
      base_url_env = "OPEN_DESIGN_BASE_URL", key_env = "OPEN_DESIGN_API_KEY",
      request_options = list(max_tokens = 8192L)
    ),
    "gpt-6-sol" = list(
      model_id = "gpt-6-sol", provider = "open-design",
      base_url_env = "OPEN_DESIGN_BASE_URL", key_env = "OPEN_DESIGN_API_KEY",
      request_options = list(max_tokens = 8192L)
    ),
    "claude-haiku-5.5" = list(
      model_id = "claude-haiku-5.5", provider = "open-design",
      base_url_env = "OPEN_DESIGN_BASE_URL", key_env = "OPEN_DESIGN_API_KEY",
      request_options = list(max_tokens = 8192L)
    ),
    "claude-sonnet-5.5" = list(
      model_id = "claude-sonnet-5.5", provider = "open-design",
      base_url_env = "OPEN_DESIGN_BASE_URL", key_env = "OPEN_DESIGN_API_KEY",
      request_options = list(max_tokens = 8192L)
    )
  )
}

hosted_api_windows_env <- function(name, scope = c("User", "Machine")) {
  scope <- match.arg(scope)
  if (.Platform$OS.type != "windows" ||
      !isTRUE(getOption("hosted_api.read_windows_env", TRUE))) {
    return("")
  }
  command <- sprintf("[Environment]::GetEnvironmentVariable('%s','%s')", name, scope)
  value <- suppressWarnings(system2(
    "powershell.exe", c("-NoProfile", "-Command", command),
    stdout = TRUE, stderr = TRUE
  ))
  if (!length(value)) "" else trimws(value[1L])
}

hosted_api_env <- function(name, required = TRUE) {
  value <- Sys.getenv(name)
  if (!nzchar(value)) value <- hosted_api_windows_env(name, "User")
  if (!nzchar(value)) value <- hosted_api_windows_env(name, "Machine")
  if (required && !nzchar(value)) {
    stop(name, " is not set. Set it as a Windows user environment variable.", call. = FALSE)
  }
  value
}

hosted_api_config <- function(model_id) {
  models <- hosted_api_models()
  if (length(model_id) != 1L || is.na(model_id) || !model_id %in% names(models)) {
    stop("Unknown hosted model: ", paste(model_id, collapse = ", "), call. = FALSE)
  }
  config <- models[[model_id]]
  config$api_key <- hosted_api_env(config$key_env)
  if (!is.null(config$base_url_env)) {
    config$base_url <- hosted_api_env(config$base_url_env)
  }
  config$base_url <- sub("/+$", "", config$base_url)
  config
}

build_hosted_api_request <- function(prompt, config, request_options = list()) {
  if (length(prompt) != 1L || is.na(prompt) || !nzchar(prompt)) {
    stop("Prompt must be one non-empty string.", call. = FALSE)
  }
  body <- list(
    model = config$model_id,
    messages = list(list(role = "user", content = prompt)),
    stream = FALSE
  )
  utils::modifyList(c(body, config$request_options), request_options)
}

hosted_api_chat_completion <- function(prompt, model_id, request_options = list(),
                                       timeout_seconds = 180, max_attempts = 4L) {
  config <- hosted_api_config(model_id)
  body <- build_hosted_api_request(prompt, config, request_options)
  endpoint <- paste0(config$base_url, "/chat/completions")
  last_error <- "unknown error"
  latency_ms <- NA_real_
  for (attempt in seq_len(max_attempts)) {
    started <- proc.time()[["elapsed"]]
    response <- tryCatch({
      request <- httr2::request(endpoint)
      request <- httr2::req_method(request, "POST")
      request <- httr2::req_headers(request, Authorization = paste("Bearer", config$api_key))
      request <- httr2::req_body_json(request, body, auto_unbox = TRUE)
      request <- httr2::req_timeout(request, timeout_seconds)
      httr2::req_perform(request)
    }, error = function(e) e)
    latency_ms <- 1000 * (proc.time()[["elapsed"]] - started)
    if (!inherits(response, "error")) {
      http_status <- httr2::resp_status(response)
      body_text <- tryCatch(httr2::resp_body_string(response), error = function(e) NA_character_)
      parsed <- tryCatch(jsonlite::fromJSON(body_text, simplifyVector = FALSE), error = function(e) NULL)
      retryable <- http_status == 429L || http_status >= 500L
      if (!retryable || attempt == max_attempts) {
        return(list(
          ok = http_status < 400L && !is.null(parsed),
          http_status = http_status,
          response = parsed,
          response_text = body_text,
          error = if (http_status < 400L && !is.null(parsed)) NULL else body_text,
          latency_ms = latency_ms,
          attempts = attempt,
          generation = body[setdiff(names(body), c("messages", "stream"))]
        ))
      }
      last_error <- paste0("HTTP ", http_status, ": ", body_text)
    } else {
      last_error <- conditionMessage(response)
    }
    if (attempt < max_attempts) Sys.sleep(min(2^attempt, 15))
  }
  list(
    ok = FALSE, http_status = NA_integer_, response = NULL,
    response_text = NA_character_, error = last_error,
    latency_ms = latency_ms, attempts = max_attempts,
    generation = body[setdiff(names(body), c("messages", "stream"))]
  )
}

finalize_hosted_api_text <- function(result) {
  if (!result$ok) {
    result$text <- NA_character_
    result$parse_error <- result$error
    return(result)
  }
  text <- tryCatch(extract_chat_text(result$response), error = function(e) e)
  empty <- length(text) == 1L && !is.na(text) && !nzchar(trimws(text))
  if (inherits(text, "error") || length(text) != 1L || is.na(text) || empty) {
    result$ok <- FALSE
    result$text <- NA_character_
    result$parse_error <- if (inherits(text, "error")) {
      conditionMessage(text)
    } else {
      "Response did not contain final message text."
    }
    return(result)
  }
  result$text <- text
  result$parse_error <- NULL
  result
}

hosted_api_chat_text <- function(prompt, model_id, ...) {
  finalize_hosted_api_text(hosted_api_chat_completion(prompt, model_id, ...))
}
