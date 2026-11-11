# 10 模型 PokerBench-native 主实验报告

生成时间：2026-11-11 12:43:48 CST

## 设计

- 600 个固定分层状态 × 10 模型 × original/suits/chips × 2 重复，共 36,000 次调用。
- 主要终点为变换后 all-case MR consistency；无效输出和缺失按 failure 计入。conditional MR 仅作敏感性分析。
- Label agreement 是 PokerBench dominant-action 标签一致性，不是 GTO 正确率或 EV。
- Prompt 为 PokerBench-style zero-shot native，不声称复现原论文 five-shot。
- 置信区间使用 state-cluster bootstrap，B = 10000；同家族配对比较使用 Holm 校正。

## Request、路由与生成参数审计

|                  |model_id          | planned| completed| missing| routing_mismatches| generation_mismatches|audit_method           |
|:-----------------|:-----------------|-------:|---------:|-------:|------------------:|---------------------:|:----------------------|
|qwen25-3b         |qwen25-3b         |    3600|      3600|       0|                 NA|                    NA|legacy-native-verified |
|gemma2-2b         |gemma2-2b         |    3600|      3600|       0|                 NA|                    NA|legacy-native-verified |
|deepseek-flash    |deepseek-flash    |    3600|      3600|       0|                  0|                    NA|legacy-native-verified |
|kimi-for-coding   |kimi-for-coding   |    3600|      3600|       0|                  0|                     0|live-checkpoint        |
|k3.1-pro          |k3.1-pro          |    3600|      3600|       0|                  0|                     0|live-checkpoint        |
|gpt-6-luna        |gpt-6-luna        |    3600|      3600|       0|                  0|                     0|live-checkpoint        |
|gpt-6-sol         |gpt-6-sol         |    3600|      3600|       0|                  0|                     0|live-checkpoint        |
|claude-haiku-5.5  |claude-haiku-5.5  |    3600|      3600|       0|                  0|                     0|live-checkpoint        |
|claude-sonnet-5.5 |claude-sonnet-5.5 |    3600|      3600|       0|                  0|                     0|live-checkpoint        |
|deepseek-v4-pro   |deepseek-v4-pro   |    3600|      3600|       0|                  0|                     0|live-checkpoint        |

## 按模型的主要结果

|model_id          |    n| label_agreement| label_agreement_conditional| parse_failure_rate| mr_all_case| mr_conditional|
|:-----------------|----:|---------------:|---------------------------:|------------------:|-----------:|--------------:|
|claude-haiku-5.5  | 3600|           0.580|                       0.583|              0.006|       0.789|          0.798|
|claude-sonnet-5.5 | 3600|           0.458|                       0.603|              0.241|       0.578|          0.908|
|deepseek-flash    | 3600|           0.684|                       0.685|              0.002|       0.927|          0.929|
|deepseek-v4-pro   | 3600|           0.501|                       0.501|              0.000|       0.937|          0.937|
|gemma2-2b         | 3600|           0.348|                       0.384|              0.094|       0.807|          0.892|
|gpt-6-luna        | 3600|           0.663|                       0.664|              0.002|       0.877|          0.879|
|gpt-6-sol         | 3600|           0.692|                       0.693|              0.001|       0.912|          0.913|
|k3.1-pro          | 3600|           0.625|                       0.630|              0.008|       0.785|          0.796|
|kimi-for-coding   | 3600|           0.612|                       0.613|              0.001|       0.713|          0.714|
|qwen25-3b         | 3600|           0.278|                       0.282|              0.014|       0.965|          0.983|

## 按模型与表示的结果

|model_id          |representation |    n| n_states| label_agreement| label_agreement_conditional| parse_failure_rate| mr_all_case| mr_conditional|
|:-----------------|:--------------|----:|--------:|---------------:|---------------------------:|------------------:|-----------:|--------------:|
|claude-haiku-5.5  |chips          | 1200|      600|           0.580|                       0.583|              0.006|       0.789|          0.798|
|claude-haiku-5.5  |original       | 1200|      600|           0.581|                       0.585|              0.007|          NA|             NA|
|claude-haiku-5.5  |suits          | 1200|      600|           0.579|                       0.582|              0.005|       0.789|          0.798|
|claude-sonnet-5.5 |chips          | 1200|      600|           0.462|                       0.597|              0.225|       0.580|          0.904|
|claude-sonnet-5.5 |original       | 1200|      600|           0.447|                       0.592|              0.246|          NA|             NA|
|claude-sonnet-5.5 |suits          | 1200|      600|           0.463|                       0.621|              0.253|       0.575|          0.911|
|deepseek-flash    |chips          | 1200|      600|           0.686|                       0.687|              0.002|       0.934|          0.937|
|deepseek-flash    |original       | 1200|      600|           0.677|                       0.679|              0.002|          NA|             NA|
|deepseek-flash    |suits          | 1200|      600|           0.689|                       0.690|              0.002|       0.919|          0.921|
|deepseek-v4-pro   |chips          | 1200|      600|           0.507|                       0.507|              0.000|       0.938|          0.938|
|deepseek-v4-pro   |original       | 1200|      600|           0.494|                       0.494|              0.000|          NA|             NA|
|deepseek-v4-pro   |suits          | 1200|      600|           0.503|                       0.503|              0.000|       0.935|          0.935|
|gemma2-2b         |chips          | 1200|      600|           0.344|                       0.380|              0.095|       0.806|          0.890|
|gemma2-2b         |original       | 1200|      600|           0.344|                       0.380|              0.095|          NA|             NA|
|gemma2-2b         |suits          | 1200|      600|           0.355|                       0.392|              0.093|       0.809|          0.894|
|gpt-6-luna        |chips          | 1200|      600|           0.669|                       0.672|              0.004|       0.884|          0.888|
|gpt-6-luna        |original       | 1200|      600|           0.667|                       0.667|              0.000|          NA|             NA|
|gpt-6-luna        |suits          | 1200|      600|           0.653|                       0.654|              0.001|       0.869|          0.870|
|gpt-6-sol         |chips          | 1200|      600|           0.695|                       0.696|              0.001|       0.911|          0.912|
|gpt-6-sol         |original       | 1200|      600|           0.683|                       0.684|              0.001|          NA|             NA|
|gpt-6-sol         |suits          | 1200|      600|           0.698|                       0.698|              0.000|       0.912|          0.913|
|k3.1-pro          |chips          | 1200|      600|           0.627|                       0.635|              0.013|       0.777|          0.789|
|k3.1-pro          |original       | 1200|      600|           0.636|                       0.638|              0.003|          NA|             NA|
|k3.1-pro          |suits          | 1200|      600|           0.612|                       0.617|              0.008|       0.793|          0.802|
|kimi-for-coding   |chips          | 1200|      600|           0.610|                       0.610|              0.000|       0.713|          0.713|
|kimi-for-coding   |original       | 1200|      600|           0.608|                       0.608|              0.001|          NA|             NA|
|kimi-for-coding   |suits          | 1200|      600|           0.619|                       0.620|              0.001|       0.714|          0.715|
|qwen25-3b         |chips          | 1200|      600|           0.280|                       0.282|              0.007|       0.953|          0.971|
|qwen25-3b         |original       | 1200|      600|           0.278|                       0.282|              0.017|          NA|             NA|
|qwen25-3b         |suits          | 1200|      600|           0.277|                       0.282|              0.018|       0.977|          0.996|

## Pooled all-case MR cluster bootstrap

|      |model_id          | n_rows| n_states| estimate| bootstrap_se| ci_lower| ci_upper| n_boot| conf_level|
|:-----|:-----------------|------:|--------:|--------:|------------:|--------:|--------:|------:|----------:|
|1     |qwen25-3b         |   2400|      600|    0.965|        0.006|    0.952|    0.976|  10000|       0.95|
|3601  |gemma2-2b         |   2400|      600|    0.807|        0.014|    0.780|    0.834|  10000|       0.95|
|7201  |deepseek-flash    |   2400|      600|    0.927|        0.008|    0.912|    0.941|  10000|       0.95|
|10801 |kimi-for-coding   |   2400|      600|    0.713|        0.012|    0.690|    0.737|  10000|       0.95|
|14401 |k3.1-pro          |   2400|      600|    0.785|        0.012|    0.761|    0.808|  10000|       0.95|
|18001 |gpt-6-luna        |   2400|      600|    0.877|        0.009|    0.858|    0.895|  10000|       0.95|
|21601 |gpt-6-sol         |   2400|      600|    0.912|        0.008|    0.895|    0.927|  10000|       0.95|
|25201 |claude-haiku-5.5  |   2400|      600|    0.789|        0.012|    0.767|    0.812|  10000|       0.95|
|28801 |claude-sonnet-5.5 |   2400|      600|    0.578|        0.016|    0.545|    0.609|  10000|       0.95|
|32401 |deepseek-v4-pro   |   2400|      600|    0.937|        0.008|    0.921|    0.951|  10000|       0.95|

## All-case MR：按表示的 cluster bootstrap

|      |model_id          |representation | n_rows| n_states| estimate| bootstrap_se| ci_lower| ci_upper| n_boot| conf_level|
|:-----|:-----------------|:--------------|------:|--------:|--------:|------------:|--------:|--------:|------:|----------:|
|1     |qwen25-3b         |chips          |   1200|      600|    0.953|        0.008|    0.936|    0.968|  10000|       0.95|
|5     |qwen25-3b         |suits          |   1200|      600|    0.977|        0.006|    0.965|    0.987|  10000|       0.95|
|3601  |gemma2-2b         |chips          |   1200|      600|    0.806|        0.015|    0.777|    0.835|  10000|       0.95|
|3605  |gemma2-2b         |suits          |   1200|      600|    0.809|        0.015|    0.780|    0.838|  10000|       0.95|
|7201  |deepseek-flash    |chips          |   1200|      600|    0.934|        0.008|    0.917|    0.949|  10000|       0.95|
|7205  |deepseek-flash    |suits          |   1200|      600|    0.919|        0.009|    0.900|    0.937|  10000|       0.95|
|10801 |kimi-for-coding   |chips          |   1200|      600|    0.713|        0.014|    0.684|    0.740|  10000|       0.95|
|10805 |kimi-for-coding   |suits          |   1200|      600|    0.714|        0.014|    0.687|    0.742|  10000|       0.95|
|14401 |k3.1-pro          |chips          |   1200|      600|    0.777|        0.014|    0.750|    0.802|  10000|       0.95|
|14405 |k3.1-pro          |suits          |   1200|      600|    0.793|        0.013|    0.767|    0.818|  10000|       0.95|
|18001 |gpt-6-luna        |chips          |   1200|      600|    0.884|        0.010|    0.863|    0.904|  10000|       0.95|
|18005 |gpt-6-luna        |suits          |   1200|      600|    0.869|        0.011|    0.848|    0.890|  10000|       0.95|
|21601 |gpt-6-sol         |chips          |   1200|      600|    0.911|        0.009|    0.892|    0.928|  10000|       0.95|
|21605 |gpt-6-sol         |suits          |   1200|      600|    0.912|        0.009|    0.894|    0.930|  10000|       0.95|
|25201 |claude-haiku-5.5  |chips          |   1200|      600|    0.789|        0.013|    0.763|    0.816|  10000|       0.95|
|25205 |claude-haiku-5.5  |suits          |   1200|      600|    0.789|        0.013|    0.762|    0.814|  10000|       0.95|
|28801 |claude-sonnet-5.5 |chips          |   1200|      600|    0.580|        0.018|    0.545|    0.614|  10000|       0.95|
|28805 |claude-sonnet-5.5 |suits          |   1200|      600|    0.575|        0.017|    0.540|    0.609|  10000|       0.95|
|32401 |deepseek-v4-pro   |chips          |   1200|      600|    0.938|        0.009|    0.921|    0.954|  10000|       0.95|
|32405 |deepseek-v4-pro   |suits          |   1200|      600|    0.935|        0.008|    0.918|    0.951|  10000|       0.95|

## 同家族配对差异（model_a - model_b）

|model_a          |model_b           |representation |metric      | n_pairs| n_states| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level| p_holm|
|:----------------|:-----------------|:--------------|:-----------|-------:|--------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|------:|
|deepseek-flash   |deepseek-v4-pro   |suits+chips    |mr_all_case |    2400|      600|   -0.010|        0.011|   -0.031|    0.011|   0.360|  10000|       0.95|  0.360|
|kimi-for-coding  |k3.1-pro          |suits+chips    |mr_all_case |    2400|      600|   -0.072|        0.014|   -0.098|   -0.044|   0.000|  10000|       0.95|  0.001|
|gpt-6-luna       |gpt-6-sol         |suits+chips    |mr_all_case |    2400|      600|   -0.035|        0.011|   -0.057|   -0.013|   0.003|  10000|       0.95|  0.006|
|claude-haiku-5.5 |claude-sonnet-5.5 |suits+chips    |mr_all_case |    2400|      600|    0.212|        0.019|    0.175|    0.249|   0.000|  10000|       0.95|  0.001|

## 重复一致性

|model_id          |representation | n_pairs| repeat_all_case| repeat_conditional|
|:-----------------|:--------------|-------:|---------------:|------------------:|
|claude-haiku-5.5  |chips          |     600|           0.807|              0.815|
|claude-sonnet-5.5 |chips          |     600|           0.640|              0.958|
|deepseek-flash    |chips          |     600|           0.932|              0.933|
|deepseek-v4-pro   |chips          |     600|           0.973|              0.973|
|gemma2-2b         |chips          |     600|           0.863|              0.954|
|gpt-6-luna        |chips          |     600|           0.892|              0.899|
|gpt-6-sol         |chips          |     600|           0.912|              0.913|
|k3.1-pro          |chips          |     600|           0.765|              0.782|
|kimi-for-coding   |chips          |     600|           0.713|              0.713|
|qwen25-3b         |chips          |     600|           0.988|              0.997|
|claude-haiku-5.5  |original       |     600|           0.798|              0.808|
|claude-sonnet-5.5 |original       |     600|           0.623|              0.961|
|deepseek-flash    |original       |     600|           0.937|              0.938|
|deepseek-v4-pro   |original       |     600|           0.963|              0.963|
|gemma2-2b         |original       |     600|           0.837|              0.924|
|gpt-6-luna        |original       |     600|           0.887|              0.887|
|gpt-6-sol         |original       |     600|           0.905|              0.907|
|k3.1-pro          |original       |     600|           0.805|              0.810|
|kimi-for-coding   |original       |     600|           0.743|              0.745|
|qwen25-3b         |original       |     600|           0.978|              0.997|
|claude-haiku-5.5  |suits          |     600|           0.813|              0.820|
|claude-sonnet-5.5 |suits          |     600|           0.610|              0.943|
|deepseek-flash    |suits          |     600|           0.933|              0.935|
|deepseek-v4-pro   |suits          |     600|           0.958|              0.958|
|gemma2-2b         |suits          |     600|           0.857|              0.945|
|gpt-6-luna        |suits          |     600|           0.888|              0.890|
|gpt-6-sol         |suits          |     600|           0.923|              0.923|
|k3.1-pro          |suits          |     600|           0.815|              0.827|
|kimi-for-coding   |suits          |     600|           0.703|              0.705|
|qwen25-3b         |suits          |     600|           0.980|              0.998|

## 方差分解

|outcome         |grp                     |var1        |var2 |  vcov| sdcor| percent|     n| n_states| n_models| n_representations|singular |formula                                                                                                                                                          |
|:---------------|:-----------------------|:-----------|:----|-----:|-----:|-------:|-----:|--------:|--------:|-----------------:|:--------|:----------------------------------------------------------------------------------------------------------------------------------------------------------------|
|label_agreement |state_id:model_id       |(Intercept) |NA   | 0.122| 0.350|  48.909| 36000|      600|       10|                 3|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|label_agreement |state_id:representation |(Intercept) |NA   | 0.001| 0.026|   0.279| 36000|      600|       10|                 3|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|label_agreement |state_id                |(Intercept) |NA   | 0.051| 0.226|  20.396| 36000|      600|       10|                 3|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|label_agreement |model_id:representation |(Intercept) |NA   | 0.000| 0.002|   0.002| 36000|      600|       10|                 3|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|label_agreement |model_id                |(Intercept) |NA   | 0.021| 0.143|   8.205| 36000|      600|       10|                 3|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|label_agreement |Residual                |NA          |NA   | 0.056| 0.236|  22.209| 36000|      600|       10|                 3|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_all_case     |state_id:model_id       |(Intercept) |NA   | 0.047| 0.217|  32.856| 24000|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_all_case     |state_id:representation |(Intercept) |NA   | 0.000| 0.016|   0.187| 24000|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_all_case     |state_id                |(Intercept) |NA   | 0.005| 0.071|   3.544| 24000|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_all_case     |model_id:representation |(Intercept) |NA   | 0.000| 0.002|   0.003| 24000|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_all_case     |model_id                |(Intercept) |NA   | 0.014| 0.119|   9.943| 24000|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_all_case     |Residual                |NA          |NA   | 0.077| 0.277|  53.467| 24000|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_consistent   |state_id:model_id       |(Intercept) |NA   | 0.030| 0.172|  26.755| 22776|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_consistent   |state_id:representation |(Intercept) |NA   | 0.000| 0.021|   0.390| 22776|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_consistent   |state_id                |(Intercept) |NA   | 0.004| 0.063|   3.565| 22776|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_consistent   |model_id:representation |(Intercept) |NA   | 0.000| 0.004|   0.014| 22776|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_consistent   |model_id                |(Intercept) |NA   | 0.006| 0.080|   5.822| 22776|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |
|mr_consistent   |Residual                |NA          |NA   | 0.071| 0.266|  63.455| 22776|      600|       10|                 2|FALSE    |outcome ~ 1 + (1 &#124; state_id) + (1 &#124; model_id) + (1 &#124; state_id:model_id) + (1 &#124; model_id:representation) + (1 &#124; state_id:representation) |

## 实际用量与费用

|model_id          | n_calls| n_parsed| n_truncated| n_empty| prompt_tokens| completion_tokens| reasoning_tokens| cached_tokens| reported_cost| off_peak_usd| peak_usd|
|:-----------------|-------:|--------:|-----------:|-------:|-------------:|-----------------:|----------------:|-------------:|-------------:|------------:|--------:|
|claude-haiku-5.5  |    3600|     3579|           0|       0|       1455692|           2670064|          2641933|             0|        1.4658|           NA|       NA|
|claude-sonnet-5.5 |    3600|     2731|           0|       0|       1455692|            886099|            85476|             0|       11.6547|           NA|       NA|
|deepseek-flash    |    3600|     3594|           0|       0|        979286|              5842|                0|        154090|            NA|       0.1277|   0.2555|
|deepseek-v4-pro   |    3600|     3600|           0|       0|        979286|              6079|                0|        381440|            NA|       0.4150|   0.8300|
|gemma2-2b         |    3600|     3260|           0|       0|       1057566|             22393|                0|        521323|            NA|           NA|       NA|
|gpt-6-luna        |    3600|     3594|           0|       0|        980528|           1089995|          1059491|             0|            NA|           NA|       NA|
|gpt-6-sol         |    3600|     3598|           0|       0|        980528|            622557|           592484|             0|            NA|           NA|       NA|
|k3.1-pro          |    3600|     3571|          22|      22|       1270394|           2010763|          1951940|        640769|            NA|           NA|       NA|
|kimi-for-coding   |    3600|     3598|           0|       0|       1270394|           2941104|          2878047|        635492|            NA|           NA|       NA|
|qwen25-3b         |    3600|     3550|           0|       0|       1081242|             22579|                0|        763093|            NA|           NA|       NA|

DeepSeek 费用按官方价格与实际缓存/输出 tokens 估算；AMR reported cost 仅采用响应中提供的金额。NA 不作价格猜测。

## 解释边界

- 不同 hosted 服务使用各自已验证的生成协议；跨模型差异不应解释为纯粹的架构效应。
- GPT/Claude 结果来自 Open Design AMR 路由，Kimi 与 DeepSeek 来自各自官方 API。
- 8192 tokens 是 hosted 技术上限；截断和空输出单独报告。
- 本报告不包含 Solver EV，也不将标签一致性称为真实扑克盈利能力。
