pilot_models <- function() {
  data.frame(
    model_id = c("qwen25-0.5b", "qwen25-1.5b", "qwen25-3b", "gemma2-2b"),
    engine = rep.int("llama.cpp", 4L),
    family = c("qwen2.5", "qwen2.5", "qwen2.5", "gemma2"),
    parameters = c("0.5B", "1.5B", "3B", "2B"),
    quantization = rep.int("Q4_K_M", 4L),
    path = c(
      "models/gguf/qwen2.5-0.5b-instruct-q4_k_m.gguf",
      "models/gguf/qwen2.5-1.5b-instruct-q4_k_m.gguf",
      "models/gguf/qwen2.5-3b-instruct-q4_k_m.gguf",
      "models/gguf/gemma-2-2b-it-q4_K_M.gguf"
    ),
    url = c(
      "https://modelscope.cn/models/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/master/qwen2.5-0.5b-instruct-q4_k_m.gguf",
      "https://modelscope.cn/models/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/master/qwen2.5-1.5b-instruct-q4_k_m.gguf",
      "https://modelscope.cn/models/Qwen/Qwen2.5-3B-Instruct-GGUF/resolve/master/qwen2.5-3b-instruct-q4_k_m.gguf",
      "https://modelscope.cn/models/NexaAIDev/gemma-2-2b-it-GGUF/resolve/master/gemma-2-2b-it-q4_K_M.gguf"
    ),
    stringsAsFactors = FALSE
  )
}

pilot_model_manifest <- pilot_models

model_file_status <- function(models = pilot_models(), root = ".") {
  if (!is.data.frame(models)) stop("models must be a data frame.", call. = FALSE)
  required <- c("model_id", "path")
  missing <- setdiff(required, names(models))
  if (length(missing)) stop("Model manifest is missing: ", paste(missing, collapse = ", "), call. = FALSE)
  resolved <- vapply(models$path, function(path) {
    if (grepl("^(/|[A-Za-z]:[/\\\\])", path)) path else file.path(root, path)
  }, character(1))
  exists <- file.exists(resolved)
  data.frame(
    model_id = models$model_id,
    path = models$path,
    exists = unname(exists),
    size_bytes = ifelse(exists, file.info(resolved)$size, NA_real_),
    stringsAsFactors = FALSE
  )
}

model_manifest <- pilot_models
