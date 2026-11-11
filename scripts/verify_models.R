.libPaths(c(file.path(getwd(), "Rlibs"), .libPaths()))
args <- commandArgs(trailingOnly = TRUE)
allow_missing <- "--allow-missing" %in% args
provenance <- utils::read.csv("models/provenance.csv", stringsAsFactors = FALSE)
provenance$local_path <- file.path("models/gguf", provenance$file)
provenance$exists <- file.exists(provenance$local_path)
provenance$actual_size_bytes <- ifelse(provenance$exists, file.info(provenance$local_path)$size, NA_real_)
provenance$actual_sha256 <- NA_character_
provenance$actual_sha256[provenance$exists] <- vapply(
  provenance$local_path[provenance$exists],
  function(path) digest::digest(path, algo = "sha256", file = TRUE),
  character(1)
)
provenance$status <- ifelse(!provenance$exists, "missing",
  ifelse(provenance$actual_size_bytes == provenance$size_bytes &
           provenance$actual_sha256 == provenance$sha256, "verified", "mismatch"))
utils::write.csv(provenance, "models/verification.csv", row.names = FALSE)
print(provenance[, c("model_id", "status", "size_bytes", "actual_size_bytes")])
if (any(provenance$status == "mismatch") || (!allow_missing && any(provenance$status == "missing"))) {
  quit(status = 1L)
}
