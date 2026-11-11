#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

hosted <- read.csv("data/experiment/main_native_hosted_matrix.csv", stringsAsFactors = FALSE)
pro <- read.csv("data/experiment/main_native_deepseek_pro_matrix.csv", stringsAsFactors = FALSE)
matrix <- rbind(hosted, pro)
models <- unique(matrix$model_id)
chunks <- lapply(models, function(model_id) {
  planned <- matrix[matrix$model_id == model_id, , drop = FALSE]
  checkpoint <- file.path("data/derived/main_native", model_id, "checkpoint.jsonl")
  shard_dir <- file.path("data/derived/main_native", model_id, "shards")
  shard_paths <- if (dir.exists(shard_dir)) {
    list.files(shard_dir, pattern = "checkpoint[.]jsonl$", recursive = TRUE, full.names = TRUE)
  } else {
    character()
  }
  paths <- c(checkpoint, shard_paths)
  paths <- paths[file.exists(paths)]
  details <- if (length(paths)) {
    do.call(rbind, lapply(paths, hosted_smoke_details))
  } else {
    data.frame()
  }
  if (!nrow(details)) {
    return(data.frame(model_id = model_id, planned = nrow(planned), completed = 0L,
                      remaining = nrow(planned), percent_complete = 0, parsed = 0L,
                      truncated = 0L, empty = 0L, prompt_tokens = 0, completion_tokens = 0,
                      reported_cost = NA_real_, stringsAsFactors = FALSE))
  }
  details <- details[details$request_id %in% planned$request_id, , drop = FALSE]
  latest <- details[!duplicated(details$request_id, fromLast = TRUE), , drop = FALSE]
  completed <- length(unique(details$request_id[details$status == "completed"]))
  data.frame(
    model_id = model_id, planned = nrow(planned), completed = completed,
    remaining = nrow(planned) - completed, percent_complete = 100 * completed / nrow(planned),
    parsed = sum(latest$parse_status == "ok"),
    truncated = sum(!is.na(latest$finish_reason) & latest$finish_reason == "length"),
    empty = sum(is.na(latest$response_text) | !nzchar(latest$response_text)),
    prompt_tokens = sum(details$prompt_tokens, na.rm = TRUE),
    completion_tokens = sum(details$completion_tokens, na.rm = TRUE),
    reported_cost = if (all(is.na(details$cost))) NA_real_ else sum(details$cost, na.rm = TRUE),
    stringsAsFactors = FALSE
  )
})
progress <- do.call(rbind, chunks)
rownames(progress) <- NULL
write_csv_return(progress, "data/derived/main_native/progress.csv")
print(progress, row.names = FALSE, digits = 4)
