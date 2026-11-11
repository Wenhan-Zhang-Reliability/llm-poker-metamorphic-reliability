library(targets)
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

pre_csv <- "data/raw/pokerbench/preflop_1k_test_set_game_scenario_information.csv"
post_csv <- "data/raw/pokerbench/postflop_10k_test_set_game_scenario_information.csv"
pre_json <- "data/raw/pokerbench/preflop_1k_test_set_prompt_and_label.json"
post_json <- "data/raw/pokerbench/postflop_10k_test_set_prompt_and_label.json"

list(
  tar_target(preflop_states, read_pokerbench_csv(pre_csv, "preflop")),
  tar_target(postflop_states, read_pokerbench_csv(post_csv, "postflop")),
  tar_target(
    data_summary,
    rbind(summarize_pokerbench(preflop_states, "preflop"),
          summarize_pokerbench(postflop_states, "postflop"))
  ),
  tar_target(data_summary_file, write_csv_return(data_summary, "data/derived/data_summary.csv"), format = "file"),
  tar_target(preflop_transform_audit, validate_transformations(preflop_states, "preflop")),
  tar_target(postflop_transform_audit, validate_transformations(postflop_states, "postflop")),
  tar_target(
    transform_summary_file,
    write_csv_return(
      rbind(preflop_transform_audit$summary, postflop_transform_audit$summary),
      "data/derived/transform_summary.csv"
    ),
    format = "file"
  ),
  tar_target(
    transform_failures_file,
    write_csv_return(
      rbind(preflop_transform_audit$failures, postflop_transform_audit$failures),
      "data/derived/transform_failures.csv"
    ),
    format = "file"
  ),
  tar_target(
    json_label_comparison_file,
    write_csv_return(
      rbind(compare_json_csv_labels(preflop_states, pre_json),
            compare_json_csv_labels(postflop_states, post_json)),
      "data/derived/json_label_comparison.csv"
    ),
    format = "file"
  ),
  tar_target(
    prompt_examples_file,
    write_json_return(
      list(preflop = make_prompt_examples(preflop_states),
           postflop = make_prompt_examples(postflop_states)),
      "data/derived/prompt_examples.json"
    ),
    format = "file"
  )
)
