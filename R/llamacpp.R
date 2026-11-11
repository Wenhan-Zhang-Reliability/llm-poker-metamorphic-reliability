build_chat_request <- function(prompt, temperature = 0.1, top_p = 0.95, max_tokens = 32L) {
  if (length(prompt) != 1L || is.na(prompt) || !nzchar(prompt)) {
    stop("Prompt must be one non-empty string.", call. = FALSE)
  }
  if (length(temperature) != 1L || !is.finite(temperature) || temperature < 0) {
    stop("temperature must be a finite non-negative number.", call. = FALSE)
  }
  if (length(top_p) != 1L || !is.finite(top_p) || top_p <= 0 || top_p > 1) {
    stop("top_p must be in (0, 1].", call. = FALSE)
  }
  max_tokens <- as.integer(max_tokens)
  if (length(max_tokens) != 1L || is.na(max_tokens) || max_tokens < 1L) {
    stop("max_tokens must be a positive integer.", call. = FALSE)
  }
  list(
    model = "local",
    messages = list(list(role = "user", content = prompt)),
    temperature = as.numeric(temperature),
    top_p = as.numeric(top_p),
    max_tokens = max_tokens,
    stream = FALSE
  )
}

extract_message_content <- function(content) {
  if (is.null(content)) return(NULL)
  if (is.character(content)) return(paste(content, collapse = ""))
  if (is.list(content)) {
    parts <- vapply(content, function(part) {
      if (is.list(part) && !is.null(part$text)) as.character(part$text) else ""
    }, character(1))
    return(paste(parts, collapse = ""))
  }
  NULL
}

extract_chat_text <- function(response) {
  if (inherits(response, "raw")) response <- rawToChar(response)
  if (is.character(response)) {
    if (length(response) != 1L) stop("Response must be one JSON string.", call. = FALSE)
    parsed <- tryCatch(
      jsonlite::fromJSON(response, simplifyVector = FALSE),
      error = function(e) NULL
    )
    if (is.null(parsed)) stop("Response is not valid JSON.", call. = FALSE)
    response <- parsed
  }
  if (is.character(response) && length(response) == 1L) return(response)
  if (!is.list(response)) stop("Unsupported response shape.", call. = FALSE)
  content <- NULL
  choices <- response$choices
  if (is.null(choices) && length(response) && is.list(response[[1L]]) &&
      !is.null(response[[1L]]$message)) {
    choices <- response
  }
  if (!is.null(choices) && length(choices)) {
    choice <- if (is.data.frame(choices)) {
      as.list(choices[1L, , drop = FALSE])
    } else {
      choices[[1L]]
    }
    if (is.list(choice)) {
      if (!is.null(choice$message)) {
        content <- extract_message_content(choice$message$content)
      }
      if (is.null(content) && !is.null(choice$text)) {
        content <- extract_message_content(choice$text)
      }
    }
  }
  if (is.null(content) && !is.null(response$content)) {
    content <- extract_message_content(response$content)
  }
  if (is.null(content) && !is.null(response$response)) {
    content <- extract_message_content(response$response)
  }
  if (is.null(content)) stop("Cannot extract chat text from response.", call. = FALSE)
  content
}

llama_server_path <- function(path = "tools/llama.cpp/llama-server.exe") {
  if (!file.exists(path)) stop("llama-server not found: ", path, call. = FALSE)
  normalizePath(path, winslash = "/", mustWork = TRUE)
}

wait_for_llama_health <- function(base_url, timeout_seconds = 180) {
  deadline <- Sys.time() + timeout_seconds
  repeat {
    healthy <- tryCatch({
      httr2::req_perform(httr2::request(paste0(base_url, "/health")))
      TRUE
    }, error = function(e) FALSE)
    if (healthy) return(invisible(TRUE))
    if (Sys.time() > deadline) stop("llama-server health check timed out.", call. = FALSE)
    Sys.sleep(0.5)
  }
}

start_llama_server <- function(model, port, server_path = llama_server_path(),
                               log_dir = "logs/llamacpp", ctx_size = 4096L,
                               n_gpu_layers = 999L, extra_args = character()) {
  model <- as.list(model)
  if (is.null(model$model_id) || is.null(model$path)) {
    stop("Model must contain model_id and path.", call. = FALSE)
  }
  dir.create(log_dir, recursive = TRUE, showWarnings = FALSE)
  model_path <- normalizePath(model$path, winslash = "/", mustWork = TRUE)
  args <- c(
    "--model", model_path,
    "--host", "127.0.0.1",
    "--port", as.character(port),
    "--ctx-size", as.character(ctx_size),
    "--n-gpu-layers", as.character(n_gpu_layers),
    "--parallel", "1",
    extra_args
  )
  stdout <- file.path(log_dir, paste0(model$model_id, ".out.log"))
  stderr <- file.path(log_dir, paste0(model$model_id, ".err.log"))
  process <- processx::process$new(
    server_path, args, stdout = stdout, stderr = stderr,
    cleanup = TRUE, cleanup_tree = TRUE
  )
  base_url <- paste0("http://127.0.0.1:", as.integer(port))
  tryCatch(
    wait_for_llama_health(base_url),
    error = function(e) {
      if (process$is_alive()) process$kill()
      stop("Failed to start llama-server for ", model$model_id, ": ", conditionMessage(e), call. = FALSE)
    }
  )
  list(
    model_id = model$model_id, process = process, base_url = base_url,
    stdout = stdout, stderr = stderr, args = args
  )
}

stop_llama_server <- function(server) {
  if (!is.null(server$process) && server$process$is_alive()) {
    server$process$kill()
    try(server$process$wait(2000), silent = TRUE)
  }
  invisible(TRUE)
}

llama_chat_completion <- function(server, prompt, temperature = 0.1, top_p = 0.95,
                                  max_tokens = 32L, timeout_seconds = 60,
                                  max_attempts = 3L) {
  body <- build_chat_request(prompt, temperature, top_p, max_tokens)
  last_error <- "unknown error"
  for (attempt in seq_len(max_attempts)) {
    started <- proc.time()[["elapsed"]]
    response <- tryCatch({
      request <- httr2::request(paste0(server$base_url, "/v1/chat/completions"))
      request <- httr2::req_method(request, "POST")
      request <- httr2::req_body_json(request, body, auto_unbox = TRUE)
      request <- httr2::req_timeout(request, timeout_seconds)
      httr2::req_perform(request)
    }, error = function(e) e)
    latency_ms <- 1000 * (proc.time()[["elapsed"]] - started)
    if (!inherits(response, "error")) {
      http_status <- httr2::resp_status(response)
      body_text <- tryCatch(httr2::resp_body_string(response), error = function(e) NA_character_)
      parsed <- tryCatch(jsonlite::fromJSON(body_text, simplifyVector = FALSE), error = function(e) NULL)
      if (!is.null(parsed) || http_status < 500L) {
        return(list(
          ok = http_status < 400L && !is.null(parsed),
          http_status = http_status,
          response = parsed,
          response_text = body_text,
          error = if (http_status < 400L && !is.null(parsed)) NULL else body_text,
          latency_ms = latency_ms,
          attempts = attempt
        ))
      }
      last_error <- paste0("HTTP ", http_status, ": ", body_text)
    } else {
      last_error <- conditionMessage(response)
    }
    if (attempt < max_attempts) Sys.sleep(0.5 * attempt)
  }
  list(
    ok = FALSE, http_status = NA_integer_, response = NULL,
    response_text = NA_character_, error = last_error,
    latency_ms = latency_ms, attempts = max_attempts
  )
}

llama_chat_text <- function(server, prompt, ...) {
  result <- llama_chat_completion(server, prompt, ...)
  if (!result$ok) {
    return(c(result, list(text = NA_character_, parse_error = result$error)))
  }
  text <- tryCatch(extract_chat_text(result$response), error = function(e) e)
  if (inherits(text, "error")) {
    return(c(result, list(ok = FALSE, text = NA_character_, parse_error = conditionMessage(text))))
  }
  c(result, list(text = text, parse_error = NULL))
}
