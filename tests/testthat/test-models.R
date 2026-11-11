test_that("model manifest lists four local GGUF models", {
  models <- pilot_models()
  expect_equal(nrow(models), 4)
  expect_setequal(models$model_id,
                  c("qwen25-0.5b", "qwen25-1.5b", "qwen25-3b", "gemma2-2b"))
  expect_true(all(models$engine == "llama.cpp"))
  expect_true(all(models$quantization == "Q4_K_M"))
  expect_true(all(grepl("\\.gguf$", models$path)))
  expect_true(all(grepl("^https://modelscope.cn/models/", models$url)))
  expect_equal(models$path[models$model_id == "gemma2-2b"],
               "models/gguf/gemma-2-2b-it-q4_K_M.gguf")
  expect_identical(pilot_model_manifest(), models)
})

test_that("model file status resolves relative and absolute paths", {
  models <- pilot_models()[1:2, , drop = FALSE]
  present <- tempfile(fileext = ".gguf")
  writeLines("stub", present)
  models$path <- c(present, tempfile(fileext = ".gguf"))
  status <- model_file_status(models, root = getwd())
  expect_equal(nrow(status), 2)
  expect_true(status$exists[1])
  expect_false(status$exists[2])
  expect_true(is.na(status$size_bytes[2]))
})
