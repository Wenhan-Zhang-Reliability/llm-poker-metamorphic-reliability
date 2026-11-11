deepseek_model <- function() {
  data.frame(
    model_id = "deepseek-flash",
    engine = "deepseek-api",
    family = "deepseek",
    parameters = "DeepSeek-V4.1-Flash-1017",
    quantization = "hosted",
    path = NA_character_,
    model_name = "deepseek-flash",
    url = "https://api-docs.deepseek.com/quick_start/pricing",
    stringsAsFactors = FALSE
  )
}

deepseek_windows_env <- function(scope = c("User", "Machine")) {
  scope <- match.arg(scope)
  if (.Platform$OS.type != "windows" ||
      !isTRUE(getOption("deepseek.read_windows_env", TRUE))) {
    return("")
  }
  command <- sprintf("[Environment]::GetEnvironmentVariable('DEEPSEEK_API_KEY','%s')", scope)
  value <- suppressWarnings(system2(
    "powershell.exe",
    c("-NoProfile", "-Command", command),
    stdout = TRUE, stderr = TRUE
  ))
  if (!length(value)) "" else trimws(value[1L])
}

deepseek_api_key <- function() {
  key <- Sys.getenv("DEEPSEEK_API_KEY")
  if (!nzchar(key)) key <- deepseek_windows_env("User")
  if (!nzchar(key)) key <- deepseek_windows_env("Machine")
  if (!nzchar(key)) {
    stop("DEEPSEEK_API_KEY is not set. Set it as a Windows user environment variable.", call. = FALSE)
  }
  key
}

build_deepseek_request <- function(prompt, temperature = 0.1, max_tokens = 32L,
                                   model_id = "deepseek-flash", thinking_type = "disabled") {
  if (length(prompt) != 1L || is.na(prompt) || !nzchar(prompt)) {
    stop("Prompt must be one non-empty string.", call. = FALSE)
  }
  if (length(temperature) != 1L || !is.finite(temperature) || temperature < 0) {
    stop("temperature must be a finite non-negative number.", call. = FALSE)
  }
  max_tokens <- as.integer(max_tokens)
  if (length(max_tokens) != 1L || is.na(max_tokens) || max_tokens < 1L) {
    stop("max_tokens must be a positive integer.", call. = FALSE)
  }
  list(
    model = model_id,
    messages = list(list(role = "user", content = prompt)),
    temperature = as.numeric(temperature),
    max_tokens = max_tokens,
    thinking = list(type = thinking_type),
    stream = FALSE
  )
}

deepseek_chat_completion <- function(prompt, timeout_seconds = 120, max_attempts = 5L,
                                     model_id = "deepseek-flash", max_tokens = 32L,
                                     thinking_type = "disabled") {
  body <- build_deepseek_request(prompt, max_tokens = max_tokens, model_id = model_id,
                                 thinking_type = thinking_type)
  last_error <- "unknown error"
  for (attempt in seq_len(max_attempts)) {
    started <- proc.time()[["elapsed"]]
    response <- tryCatch({
      request <- httr2::request("https://api.deepseek.com/chat/completions")
      request <- httr2::req_method(request, "POST")
      request <- httr2::req_headers(request, Authorization = paste("Bearer", deepseek_api_key()))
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

deepseek_chat_text <- function(prompt, ...) {
  result <- deepseek_chat_completion(prompt, ...)
  if (!result$ok) {
    result$text <- NA_character_
    result$parse_error <- result$error
    return(result)
  }
  text <- tryCatch(extract_chat_text(result$response), error = function(e) e)
  if (inherits(text, "error") || length(text) != 1L || is.na(text) || !nzchar(trimws(text))) {
    result$ok <- FALSE
    result$text <- NA_character_
    result$parse_error <- if (inherits(text, "error")) conditionMessage(text) else "No final message text."
    return(result)
  }
  result$text <- text
  result$parse_error <- NULL
  result
}
