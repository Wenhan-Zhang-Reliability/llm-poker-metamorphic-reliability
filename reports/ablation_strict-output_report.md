# strict-output 正式消融报告

生成时间：2026-11-11 12:41:44 CST

## 设计与审计

- 模型数：5；每模型请求数：3600；模式：full。
- 所有效果量均为 treatment − blind native，按 state × representation × repeat 配对。
- state-cluster bootstrap B=10000；每个指标的跨模型检验分别做 Holm 校正。
- 主要终点：parse_failure；解析失败在 all-case 指标中计为失败。

|                  |model_id          | planned| completed| missing| parse_failures| truncated| empty| routing_mismatches| generation_mismatches| prompt_tokens| completion_tokens| reported_cost|
|:-----------------|:-----------------|-------:|---------:|-------:|--------------:|---------:|-----:|------------------:|---------------------:|-------------:|-----------------:|-------------:|
|qwen25-3b         |qwen25-3b         |    3600|      3600|       0|             25|         0|     0|                 NA|                    NA|       1171242|             21509|            NA|
|gemma2-2b         |gemma2-2b         |    3600|      3600|       0|            396|         0|     0|                 NA|                    NA|       1151166|             17922|            NA|
|k3.1-pro          |k3.1-pro          |    3600|      3600|       0|             10|         0|     0|                  0|                     0|       1360394|            408267|            NA|
|claude-haiku-5.5  |claude-haiku-5.5  |    3600|      3600|       0|             60|         0|     0|                  0|                     0|       1603292|           2414725|        1.3540|
|claude-sonnet-5.5 |claude-sonnet-5.5 |    3600|      3600|       0|            153|         0|     1|                  0|                     0|       1603292|            240900|        5.5594|

## 主要配对结果

|model_id          |representation |metric        | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-------------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |pooled         |parse_failure |    3600|      600|   0.0139|    0.0069|  -0.0069|       0.0037|  -0.0147|  -0.0003|  0.0434|  10000|       0.95|treatment_minus_baseline | 0.0868|
|gemma2-2b         |pooled         |parse_failure |    3600|      600|   0.0944|    0.1100|   0.0156|       0.0090|  -0.0017|   0.0336|  0.0800|  10000|       0.95|treatment_minus_baseline | 0.0868|
|k3.1-pro          |pooled         |parse_failure |    3600|      600|   0.0081|    0.0028|  -0.0053|       0.0021|  -0.0094|  -0.0017|  0.0044|  10000|       0.95|treatment_minus_baseline | 0.0132|
|claude-haiku-5.5  |pooled         |parse_failure |    3600|      600|   0.0058|    0.0167|   0.0108|       0.0030|   0.0056|   0.0169|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0010|
|claude-sonnet-5.5 |pooled         |parse_failure |    3600|      600|   0.2414|    0.0425|  -0.1989|       0.0106|  -0.2194|  -0.1783|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0010|

## 条件汇总

|model_id          |    n| n_states| label_agreement| label_agreement_conditional| parse_failure_rate| mr_all_case| mr_conditional|condition     |
|:-----------------|----:|--------:|---------------:|---------------------------:|------------------:|-----------:|--------------:|:-------------|
|claude-haiku-5.5  | 3600|      600|          0.5800|                      0.5834|             0.0058|      0.7892|         0.7981|blind-native  |
|claude-sonnet-5.5 | 3600|      600|          0.4575|                      0.6031|             0.2414|      0.5775|         0.9077|blind-native  |
|gemma2-2b         | 3600|      600|          0.3478|                      0.3840|             0.0944|      0.8075|         0.8923|blind-native  |
|k3.1-pro          | 3600|      600|          0.6247|                      0.6298|             0.0081|      0.7850|         0.7956|blind-native  |
|qwen25-3b         | 3600|      600|          0.2781|                      0.2820|             0.0139|      0.9646|         0.9834|blind-native  |
|claude-haiku-5.5  | 3600|      600|          0.5697|                      0.5794|             0.0167|      0.7975|         0.8152|strict-output |
|claude-sonnet-5.5 | 3600|      600|          0.5856|                      0.6115|             0.0425|      0.8183|         0.8795|strict-output |
|gemma2-2b         | 3600|      600|          0.3931|                      0.4416|             0.1100|      0.8275|         0.9355|strict-output |
|k3.1-pro          | 3600|      600|          0.6189|                      0.6206|             0.0028|      0.7633|         0.7678|strict-output |
|qwen25-3b         | 3600|      600|          0.2981|                      0.3001|             0.0069|      0.9646|         0.9739|strict-output |

## 解析失败率配对差

|model_id          |representation |metric        | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-------------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |pooled         |parse_failure |    3600|      600|   0.0139|    0.0069|  -0.0069|       0.0037|  -0.0147|  -0.0003|  0.0434|  10000|       0.95|treatment_minus_baseline | 0.0868|
|gemma2-2b         |pooled         |parse_failure |    3600|      600|   0.0944|    0.1100|   0.0156|       0.0090|  -0.0017|   0.0336|  0.0800|  10000|       0.95|treatment_minus_baseline | 0.0868|
|k3.1-pro          |pooled         |parse_failure |    3600|      600|   0.0081|    0.0028|  -0.0053|       0.0021|  -0.0094|  -0.0017|  0.0044|  10000|       0.95|treatment_minus_baseline | 0.0132|
|claude-haiku-5.5  |pooled         |parse_failure |    3600|      600|   0.0058|    0.0167|   0.0108|       0.0030|   0.0056|   0.0169|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0010|
|claude-sonnet-5.5 |pooled         |parse_failure |    3600|      600|   0.2414|    0.0425|  -0.1989|       0.0106|  -0.2194|  -0.1783|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0010|

## All-case MR 配对差

|model_id          |representation |metric      | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-----------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |suits+chips    |mr_all_case |    2400|      600|   0.9646|    0.9646|   0.0000|       0.0061|  -0.0117|   0.0125|  1.0000|  10000|       0.95|treatment_minus_baseline | 1.0000|
|gemma2-2b         |suits+chips    |mr_all_case |    2400|      600|   0.8075|    0.8275|   0.0200|       0.0140|  -0.0071|   0.0471|  0.1578|  10000|       0.95|treatment_minus_baseline | 0.4734|
|k3.1-pro          |suits+chips    |mr_all_case |    2400|      600|   0.7850|    0.7633|  -0.0217|       0.0121|  -0.0454|   0.0021|  0.0776|  10000|       0.95|treatment_minus_baseline | 0.3104|
|claude-haiku-5.5  |suits+chips    |mr_all_case |    2400|      600|   0.7892|    0.7975|   0.0083|       0.0108|  -0.0125|   0.0300|  0.4556|  10000|       0.95|treatment_minus_baseline | 0.9111|
|claude-sonnet-5.5 |suits+chips    |mr_all_case |    2400|      600|   0.5775|    0.8183|   0.2408|       0.0166|   0.2087|   0.2733|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0010|

## Label agreement 配对差

|model_id          |representation |metric          | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:---------------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |pooled         |label_agreement |    3600|      600|   0.2781|    0.2981|   0.0200|       0.0081|   0.0044|   0.0358|  0.0124|  10000|       0.95|treatment_minus_baseline | 0.0496|
|gemma2-2b         |pooled         |label_agreement |    3600|      600|   0.3478|    0.3931|   0.0453|       0.0184|   0.0089|   0.0803|  0.0136|  10000|       0.95|treatment_minus_baseline | 0.0496|
|k3.1-pro          |pooled         |label_agreement |    3600|      600|   0.6247|    0.6189|  -0.0058|       0.0079|  -0.0214|   0.0100|  0.4740|  10000|       0.95|treatment_minus_baseline | 0.4740|
|claude-haiku-5.5  |pooled         |label_agreement |    3600|      600|   0.5800|    0.5697|  -0.0103|       0.0073|  -0.0244|   0.0039|  0.1686|  10000|       0.95|treatment_minus_baseline | 0.3372|
|claude-sonnet-5.5 |pooled         |label_agreement |    3600|      600|   0.4575|    0.5856|   0.1281|       0.0119|   0.1042|   0.1514|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0010|

## Conditional MR 配对差

|model_id          |representation |metric        | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-------------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |suits+chips    |mr_consistent |    2349|      590|   0.9842|    0.9736|  -0.0106|       0.0046|  -0.0200|  -0.0017|  0.0148|  10000|       0.95|treatment_minus_baseline | 0.0592|
|gemma2-2b         |suits+chips    |mr_consistent |    2075|      526|   0.8916|    0.9349|   0.0434|       0.0120|   0.0199|   0.0674|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0010|
|k3.1-pro          |suits+chips    |mr_consistent |    2357|      599|   0.7955|    0.7722|  -0.0233|       0.0123|  -0.0477|   0.0004|  0.0572|  10000|       0.95|treatment_minus_baseline | 0.1716|
|claude-haiku-5.5  |suits+chips    |mr_consistent |    2346|      589|   0.8014|    0.8150|   0.0136|       0.0109|  -0.0073|   0.0349|  0.2180|  10000|       0.95|treatment_minus_baseline | 0.4360|
|claude-sonnet-5.5 |suits+chips    |mr_consistent |    1482|      486|   0.9062|    0.9015|  -0.0047|       0.0124|  -0.0290|   0.0194|  0.7227|  10000|       0.95|treatment_minus_baseline | 0.7227|

## 重复一致性

|model_id          |representation | n_pairs| repeat_all_case| repeat_conditional|condition     |
|:-----------------|:--------------|-------:|---------------:|------------------:|:-------------|
|claude-haiku-5.5  |chips          |     600|          0.8067|             0.8148|blind-native  |
|claude-haiku-5.5  |original       |     600|          0.7983|             0.8078|blind-native  |
|claude-haiku-5.5  |suits          |     600|          0.8133|             0.8202|blind-native  |
|claude-sonnet-5.5 |chips          |     600|          0.6400|             0.9576|blind-native  |
|claude-sonnet-5.5 |original       |     600|          0.6233|             0.9614|blind-native  |
|claude-sonnet-5.5 |suits          |     600|          0.6100|             0.9433|blind-native  |
|gemma2-2b         |chips          |     600|          0.8633|             0.9540|blind-native  |
|gemma2-2b         |original       |     600|          0.8367|             0.9245|blind-native  |
|gemma2-2b         |suits          |     600|          0.8567|             0.9449|blind-native  |
|k3.1-pro          |chips          |     600|          0.7650|             0.7819|blind-native  |
|k3.1-pro          |original       |     600|          0.8050|             0.8104|blind-native  |
|k3.1-pro          |suits          |     600|          0.8150|             0.8274|blind-native  |
|qwen25-3b         |chips          |     600|          0.9883|             0.9966|blind-native  |
|qwen25-3b         |original       |     600|          0.9783|             0.9966|blind-native  |
|qwen25-3b         |suits          |     600|          0.9800|             0.9983|blind-native  |
|claude-haiku-5.5  |chips          |     600|          0.8100|             0.8265|strict-output |
|claude-haiku-5.5  |original       |     600|          0.8017|             0.8180|strict-output |
|claude-haiku-5.5  |suits          |     600|          0.8033|             0.8225|strict-output |
|claude-sonnet-5.5 |chips          |     600|          0.8850|             0.9568|strict-output |
|claude-sonnet-5.5 |original       |     600|          0.9050|             0.9526|strict-output |
|claude-sonnet-5.5 |suits          |     600|          0.9000|             0.9712|strict-output |
|gemma2-2b         |chips          |     600|          0.8500|             0.9641|strict-output |
|gemma2-2b         |original       |     600|          0.8583|             0.9644|strict-output |
|gemma2-2b         |suits          |     600|          0.8617|             0.9736|strict-output |
|k3.1-pro          |chips          |     600|          0.7800|             0.7813|strict-output |
|k3.1-pro          |original       |     600|          0.7717|             0.7768|strict-output |
|k3.1-pro          |suits          |     600|          0.7767|             0.7832|strict-output |
|qwen25-3b         |chips          |     600|          0.9883|             0.9933|strict-output |
|qwen25-3b         |original       |     600|          0.9850|             0.9949|strict-output |
|qwen25-3b         |suits          |     600|          0.9817|             0.9899|strict-output |

## MR 失败机制分解

|model_id          |    n| n_states| n_failures| failure_rate| protocol_failure_rate| valid_action_flip_rate| protocol_share_of_failures| valid_flip_share_of_failures|condition     |
|:-----------------|----:|--------:|----------:|------------:|---------------------:|----------------------:|--------------------------:|----------------------------:|:-------------|
|claude-haiku-5.5  | 2400|      600|        506|       0.2108|                0.0112|                 0.1996|                     0.0534|                       0.9466|blind-native  |
|claude-sonnet-5.5 | 2400|      600|       1014|       0.4225|                0.3638|                 0.0587|                     0.8609|                       0.1391|blind-native  |
|gemma2-2b         | 2400|      600|        462|       0.1925|                0.0950|                 0.0975|                     0.4935|                       0.5065|blind-native  |
|k3.1-pro          | 2400|      600|        516|       0.2150|                0.0133|                 0.2017|                     0.0620|                       0.9380|blind-native  |
|qwen25-3b         | 2400|      600|         85|       0.0354|                0.0192|                 0.0163|                     0.5412|                       0.4588|blind-native  |
|claude-haiku-5.5  | 2400|      600|        486|       0.2025|                0.0217|                 0.1808|                     0.1070|                       0.8930|strict-output |
|claude-sonnet-5.5 | 2400|      600|        436|       0.1817|                0.0696|                 0.1121|                     0.3830|                       0.6170|strict-output |
|gemma2-2b         | 2400|      600|        414|       0.1725|                0.1154|                 0.0571|                     0.6691|                       0.3309|strict-output |
|k3.1-pro          | 2400|      600|        568|       0.2367|                0.0058|                 0.2308|                     0.0246|                       0.9754|strict-output |
|qwen25-3b         | 2400|      600|         85|       0.0354|                0.0096|                 0.0258|                     0.2706|                       0.7294|strict-output |

## 实际用量

|model_id          | n_calls| n_completed| n_parsed| n_truncated| n_empty| prompt_tokens| completion_tokens| reasoning_tokens| cached_tokens| reported_cost| projected_full_calls| projected_full_prompt_tokens| projected_full_completion_tokens| projected_full_reasoning_tokens| projected_full_reported_cost| off_peak_usd| peak_usd|
|:-----------------|-------:|-----------:|--------:|-----------:|-------:|-------------:|-----------------:|----------------:|-------------:|-------------:|--------------------:|----------------------------:|--------------------------------:|-------------------------------:|----------------------------:|------------:|--------:|
|claude-haiku-5.5  |    3600|        3600|     3540|           0|       0|       1603292|           2414725|          2395050|             0|        1.3540|                 3600|                      1603292|                          2414725|                         2395050|                       1.3540|           NA|       NA|
|claude-sonnet-5.5 |    3600|        3600|     3447|           0|       1|       1603292|            240900|            74845|             0|        5.5594|                 3600|                      1603292|                           240900|                           74845|                       5.5594|           NA|       NA|
|gemma2-2b         |    3600|        3600|     3204|           0|       0|       1151166|             17922|                0|        568381|            NA|                 3600|                      1151166|                            17922|                               0|                           NA|           NA|       NA|
|k3.1-pro          |    3600|        3600|     3590|           0|       0|       1360394|            408267|           351138|        780064|            NA|                 3600|                      1360394|                           408267|                          351138|                           NA|           NA|       NA|
|qwen25-3b         |    3600|        3600|     3575|           0|       0|       1171242|             21509|                0|        807618|            NA|                 3600|                      1171242|                            21509|                               0|                           NA|           NA|       NA|
