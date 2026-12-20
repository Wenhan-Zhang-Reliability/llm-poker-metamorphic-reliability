# strict-output 正式消融报告

生成时间：2026-12-21 03:33:51 CST

## 设计与审计

- 模型数：10；每模型请求数：3600；模式：full。
- 所有效果量均为 treatment − blind native，按 state × representation × repeat 配对。
- state-cluster bootstrap B=10000；每个指标的跨模型检验分别做 Holm 校正。
- 主要终点：parse_failure；解析失败在 all-case 指标中计为失败。

|                  |model_id          | planned| completed| missing| parse_failures| truncated| empty| routing_mismatches| generation_mismatches| prompt_tokens| completion_tokens| reported_cost|
|:-----------------|:-----------------|-------:|---------:|-------:|--------------:|---------:|-----:|------------------:|---------------------:|-------------:|-----------------:|-------------:|
|qwen25-3b         |qwen25-3b         |    3600|      3600|       0|             25|         0|     0|                 NA|                    NA|       1171242|             21509|            NA|
|gemma2-2b         |gemma2-2b         |    3600|      3600|       0|            396|         0|     0|                 NA|                    NA|       1151166|             17922|            NA|
|deepseek-flash    |deepseek-flash    |    3600|      3600|       0|             35|         0|     0|                  0|                     0|       1069286|              6071|            NA|
|kimi-for-coding   |kimi-for-coding   |    3600|      3600|       0|              0|         0|     0|                  0|                     0|       1374794|           1149833|            NA|
|k3.1-pro          |k3.1-pro          |    3600|      3600|       0|             10|         0|     0|                  0|                     0|       1360394|            408267|            NA|
|gpt-6-luna        |gpt-6-luna        |    3600|      3600|       0|              1|         0|     0|                  0|                     0|      13512128|            486152|            NA|
|gpt-6-sol         |gpt-6-sol         |    3600|      3600|       0|              3|         0|     0|                  0|                     0|       1070528|            884127|            NA|
|claude-haiku-5.5  |claude-haiku-5.5  |    3600|      3600|       0|             60|         0|     0|                  0|                     0|       1603292|           2414725|        1.3540|
|claude-sonnet-5.5 |claude-sonnet-5.5 |    3600|      3600|       0|            153|         0|     1|                  0|                     0|       1603292|            240900|        5.5594|
|deepseek-v4-pro   |deepseek-v4-pro   |    3600|      3600|       0|              0|         0|     0|                  0|                     0|       1069286|              5501|            NA|

## 主要配对结果

|model_id          |representation |metric        | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-------------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |pooled         |parse_failure |    3600|      600|   0.0139|    0.0069|  -0.0069|       0.0037|  -0.0147|  -0.0003|  0.0434|  10000|       0.95|treatment_minus_baseline | 0.2604|
|gemma2-2b         |pooled         |parse_failure |    3600|      600|   0.0944|    0.1100|   0.0156|       0.0090|  -0.0017|   0.0336|  0.0800|  10000|       0.95|treatment_minus_baseline | 0.3200|
|deepseek-flash    |pooled         |parse_failure |    3600|      600|   0.0017|    0.0097|   0.0081|       0.0031|   0.0022|   0.0144|  0.0074|  10000|       0.95|treatment_minus_baseline | 0.0518|
|kimi-for-coding   |pooled         |parse_failure |    3600|      600|   0.0006|    0.0000|  -0.0006|       0.0004|  -0.0014|   0.0000|  0.2730|  10000|       0.95|treatment_minus_baseline | 0.8189|
|k3.1-pro          |pooled         |parse_failure |    3600|      600|   0.0081|    0.0028|  -0.0053|       0.0021|  -0.0094|  -0.0014|  0.0058|  10000|       0.95|treatment_minus_baseline | 0.0464|
|gpt-6-luna        |pooled         |parse_failure |    3600|      600|   0.0017|    0.0003|  -0.0014|       0.0007|  -0.0028|   0.0000|  0.0614|  10000|       0.95|treatment_minus_baseline | 0.3070|
|gpt-6-sol         |pooled         |parse_failure |    3600|      600|   0.0006|    0.0008|   0.0003|       0.0007|  -0.0011|   0.0017|  0.8897|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-haiku-5.5  |pooled         |parse_failure |    3600|      600|   0.0058|    0.0167|   0.0108|       0.0030|   0.0056|   0.0169|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|claude-sonnet-5.5 |pooled         |parse_failure |    3600|      600|   0.2414|    0.0425|  -0.1989|       0.0106|  -0.2200|  -0.1783|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|deepseek-v4-pro   |pooled         |parse_failure |    3600|      600|   0.0000|    0.0000|   0.0000|       0.0000|   0.0000|   0.0000|  1.0000|  10000|       0.95|treatment_minus_baseline | 1.0000|

## 条件汇总

|model_id          |    n| n_states| label_agreement| label_agreement_conditional| parse_failure_rate| mr_all_case| mr_conditional|condition     |
|:-----------------|----:|--------:|---------------:|---------------------------:|------------------:|-----------:|--------------:|:-------------|
|claude-haiku-5.5  | 3600|      600|          0.5800|                      0.5834|             0.0058|      0.7892|         0.7981|blind-native  |
|claude-sonnet-5.5 | 3600|      600|          0.4575|                      0.6031|             0.2414|      0.5775|         0.9077|blind-native  |
|deepseek-flash    | 3600|      600|          0.6842|                      0.6853|             0.0017|      0.9267|         0.9290|blind-native  |
|deepseek-v4-pro   | 3600|      600|          0.5014|                      0.5014|             0.0000|      0.9367|         0.9367|blind-native  |
|gemma2-2b         | 3600|      600|          0.3478|                      0.3840|             0.0944|      0.8075|         0.8923|blind-native  |
|gpt-6-luna        | 3600|      600|          0.6631|                      0.6642|             0.0017|      0.8767|         0.8789|blind-native  |
|gpt-6-sol         | 3600|      600|          0.6922|                      0.6926|             0.0006|      0.9117|         0.9128|blind-native  |
|k3.1-pro          | 3600|      600|          0.6247|                      0.6298|             0.0081|      0.7850|         0.7956|blind-native  |
|kimi-for-coding   | 3600|      600|          0.6122|                      0.6126|             0.0006|      0.7133|         0.7142|blind-native  |
|qwen25-3b         | 3600|      600|          0.2781|                      0.2820|             0.0139|      0.9646|         0.9834|blind-native  |
|claude-haiku-5.5  | 3600|      600|          0.5697|                      0.5794|             0.0167|      0.7975|         0.8152|strict-output |
|claude-sonnet-5.5 | 3600|      600|          0.5856|                      0.6115|             0.0425|      0.8183|         0.8795|strict-output |
|deepseek-flash    | 3600|      600|          0.6408|                      0.6471|             0.0097|      0.9100|         0.9231|strict-output |
|deepseek-v4-pro   | 3600|      600|          0.5236|                      0.5236|             0.0000|      0.9212|         0.9212|strict-output |
|gemma2-2b         | 3600|      600|          0.3931|                      0.4416|             0.1100|      0.8275|         0.9355|strict-output |
|gpt-6-luna        | 3600|      600|          0.6400|                      0.6402|             0.0003|      0.7754|         0.7757|strict-output |
|gpt-6-sol         | 3600|      600|          0.6411|                      0.6416|             0.0008|      0.8067|         0.8077|strict-output |
|k3.1-pro          | 3600|      600|          0.6189|                      0.6206|             0.0028|      0.7633|         0.7678|strict-output |
|kimi-for-coding   | 3600|      600|          0.5597|                      0.5597|             0.0000|      0.6912|         0.6912|strict-output |
|qwen25-3b         | 3600|      600|          0.2981|                      0.3001|             0.0069|      0.9646|         0.9739|strict-output |

## 解析失败率配对差

|model_id          |representation |metric        | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-------------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |pooled         |parse_failure |    3600|      600|   0.0139|    0.0069|  -0.0069|       0.0037|  -0.0147|  -0.0003|  0.0434|  10000|       0.95|treatment_minus_baseline | 0.2604|
|gemma2-2b         |pooled         |parse_failure |    3600|      600|   0.0944|    0.1100|   0.0156|       0.0090|  -0.0017|   0.0336|  0.0800|  10000|       0.95|treatment_minus_baseline | 0.3200|
|deepseek-flash    |pooled         |parse_failure |    3600|      600|   0.0017|    0.0097|   0.0081|       0.0031|   0.0022|   0.0144|  0.0074|  10000|       0.95|treatment_minus_baseline | 0.0518|
|kimi-for-coding   |pooled         |parse_failure |    3600|      600|   0.0006|    0.0000|  -0.0006|       0.0004|  -0.0014|   0.0000|  0.2730|  10000|       0.95|treatment_minus_baseline | 0.8189|
|k3.1-pro          |pooled         |parse_failure |    3600|      600|   0.0081|    0.0028|  -0.0053|       0.0021|  -0.0094|  -0.0014|  0.0058|  10000|       0.95|treatment_minus_baseline | 0.0464|
|gpt-6-luna        |pooled         |parse_failure |    3600|      600|   0.0017|    0.0003|  -0.0014|       0.0007|  -0.0028|   0.0000|  0.0614|  10000|       0.95|treatment_minus_baseline | 0.3070|
|gpt-6-sol         |pooled         |parse_failure |    3600|      600|   0.0006|    0.0008|   0.0003|       0.0007|  -0.0011|   0.0017|  0.8897|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-haiku-5.5  |pooled         |parse_failure |    3600|      600|   0.0058|    0.0167|   0.0108|       0.0030|   0.0056|   0.0169|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|claude-sonnet-5.5 |pooled         |parse_failure |    3600|      600|   0.2414|    0.0425|  -0.1989|       0.0106|  -0.2200|  -0.1783|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|deepseek-v4-pro   |pooled         |parse_failure |    3600|      600|   0.0000|    0.0000|   0.0000|       0.0000|   0.0000|   0.0000|  1.0000|  10000|       0.95|treatment_minus_baseline | 1.0000|

## All-case MR 配对差

|model_id          |representation |metric      | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-----------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |suits+chips    |mr_all_case |    2400|      600|   0.9646|    0.9646|   0.0000|       0.0061|  -0.0117|   0.0125|  1.0000|  10000|       0.95|treatment_minus_baseline | 1.0000|
|gemma2-2b         |suits+chips    |mr_all_case |    2400|      600|   0.8075|    0.8275|   0.0200|       0.0140|  -0.0071|   0.0471|  0.1578|  10000|       0.95|treatment_minus_baseline | 0.6659|
|deepseek-flash    |suits+chips    |mr_all_case |    2400|      600|   0.9267|    0.9100|  -0.0167|       0.0102|  -0.0362|   0.0037|  0.1110|  10000|       0.95|treatment_minus_baseline | 0.6659|
|kimi-for-coding   |suits+chips    |mr_all_case |    2400|      600|   0.7133|    0.6912|  -0.0221|       0.0151|  -0.0517|   0.0079|  0.1526|  10000|       0.95|treatment_minus_baseline | 0.6659|
|k3.1-pro          |suits+chips    |mr_all_case |    2400|      600|   0.7850|    0.7633|  -0.0217|       0.0122|  -0.0462|   0.0021|  0.0766|  10000|       0.95|treatment_minus_baseline | 0.5361|
|gpt-6-luna        |suits+chips    |mr_all_case |    2400|      600|   0.8767|    0.7754|  -0.1013|       0.0128|  -0.1262|  -0.0758|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|gpt-6-sol         |suits+chips    |mr_all_case |    2400|      600|   0.9117|    0.8067|  -0.1050|       0.0117|  -0.1283|  -0.0829|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|claude-haiku-5.5  |suits+chips    |mr_all_case |    2400|      600|   0.7892|    0.7975|   0.0083|       0.0106|  -0.0121|   0.0292|  0.4380|  10000|       0.95|treatment_minus_baseline | 0.8759|
|claude-sonnet-5.5 |suits+chips    |mr_all_case |    2400|      600|   0.5775|    0.8183|   0.2408|       0.0164|   0.2092|   0.2729|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|deepseek-v4-pro   |suits+chips    |mr_all_case |    2400|      600|   0.9367|    0.9212|  -0.0154|       0.0097|  -0.0346|   0.0038|  0.1196|  10000|       0.95|treatment_minus_baseline | 0.6659|

## Label agreement 配对差

|model_id          |representation |metric          | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:---------------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |pooled         |label_agreement |    3600|      600|   0.2781|    0.2981|   0.0200|       0.0081|   0.0044|   0.0358|  0.0124|  10000|       0.95|treatment_minus_baseline | 0.0620|
|gemma2-2b         |pooled         |label_agreement |    3600|      600|   0.3478|    0.3931|   0.0453|       0.0184|   0.0089|   0.0803|  0.0136|  10000|       0.95|treatment_minus_baseline | 0.0620|
|deepseek-flash    |pooled         |label_agreement |    3600|      600|   0.6842|    0.6408|  -0.0433|       0.0108|  -0.0644|  -0.0219|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|kimi-for-coding   |pooled         |label_agreement |    3600|      600|   0.6122|    0.5597|  -0.0525|       0.0116|  -0.0756|  -0.0306|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|k3.1-pro          |pooled         |label_agreement |    3600|      600|   0.6247|    0.6189|  -0.0058|       0.0080|  -0.0214|   0.0100|  0.4614|  10000|       0.95|treatment_minus_baseline | 0.4614|
|gpt-6-luna        |pooled         |label_agreement |    3600|      600|   0.6631|    0.6400|  -0.0231|       0.0110|  -0.0450|  -0.0014|  0.0392|  10000|       0.95|treatment_minus_baseline | 0.1176|
|gpt-6-sol         |pooled         |label_agreement |    3600|      600|   0.6922|    0.6411|  -0.0511|       0.0100|  -0.0706|  -0.0311|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|claude-haiku-5.5  |pooled         |label_agreement |    3600|      600|   0.5800|    0.5697|  -0.0103|       0.0073|  -0.0244|   0.0036|  0.1652|  10000|       0.95|treatment_minus_baseline | 0.3304|
|claude-sonnet-5.5 |pooled         |label_agreement |    3600|      600|   0.4575|    0.5856|   0.1281|       0.0120|   0.1050|   0.1519|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|deepseek-v4-pro   |pooled         |label_agreement |    3600|      600|   0.5014|    0.5236|   0.0222|       0.0087|   0.0053|   0.0394|  0.0084|  10000|       0.95|treatment_minus_baseline | 0.0504|

## Conditional MR 配对差

|model_id          |representation |metric        | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-------------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |suits+chips    |mr_consistent |    2349|      590|   0.9842|    0.9736|  -0.0106|       0.0046|  -0.0200|  -0.0017|  0.0148|  10000|       0.95|treatment_minus_baseline | 0.1036|
|gemma2-2b         |suits+chips    |mr_consistent |    2075|      526|   0.8916|    0.9349|   0.0434|       0.0120|   0.0199|   0.0674|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|deepseek-flash    |suits+chips    |mr_consistent |    2360|      596|   0.9280|    0.9229|  -0.0051|       0.0091|  -0.0229|   0.0128|  0.5987|  10000|       0.95|treatment_minus_baseline | 1.0000|
|kimi-for-coding   |suits+chips    |mr_consistent |    2397|      600|   0.7142|    0.6917|  -0.0225|       0.0151|  -0.0517|   0.0071|  0.1420|  10000|       0.95|treatment_minus_baseline | 0.5979|
|k3.1-pro          |suits+chips    |mr_consistent |    2357|      599|   0.7955|    0.7722|  -0.0233|       0.0121|  -0.0472|   0.0004|  0.0564|  10000|       0.95|treatment_minus_baseline | 0.3384|
|gpt-6-luna        |suits+chips    |mr_consistent |    2393|      600|   0.8788|    0.7756|  -0.1032|       0.0127|  -0.1282|  -0.0781|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|gpt-6-sol         |suits+chips    |mr_consistent |    2394|      600|   0.9127|    0.8079|  -0.1048|       0.0117|  -0.1279|  -0.0829|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|claude-haiku-5.5  |suits+chips    |mr_consistent |    2346|      589|   0.8014|    0.8150|   0.0136|       0.0107|  -0.0069|   0.0345|  0.2106|  10000|       0.95|treatment_minus_baseline | 0.6317|
|claude-sonnet-5.5 |suits+chips    |mr_consistent |    1482|      486|   0.9062|    0.9015|  -0.0047|       0.0126|  -0.0296|   0.0200|  0.7219|  10000|       0.95|treatment_minus_baseline | 1.0000|
|deepseek-v4-pro   |suits+chips    |mr_consistent |    2400|      600|   0.9367|    0.9212|  -0.0154|       0.0097|  -0.0346|   0.0037|  0.1196|  10000|       0.95|treatment_minus_baseline | 0.5979|

## 重复一致性

|model_id          |representation | n_pairs| repeat_all_case| repeat_conditional|condition     |
|:-----------------|:--------------|-------:|---------------:|------------------:|:-------------|
|claude-haiku-5.5  |chips          |     600|          0.8067|             0.8148|blind-native  |
|claude-haiku-5.5  |original       |     600|          0.7983|             0.8078|blind-native  |
|claude-haiku-5.5  |suits          |     600|          0.8133|             0.8202|blind-native  |
|claude-sonnet-5.5 |chips          |     600|          0.6400|             0.9576|blind-native  |
|claude-sonnet-5.5 |original       |     600|          0.6233|             0.9614|blind-native  |
|claude-sonnet-5.5 |suits          |     600|          0.6100|             0.9433|blind-native  |
|deepseek-flash    |chips          |     600|          0.9317|             0.9332|blind-native  |
|deepseek-flash    |original       |     600|          0.9367|             0.9382|blind-native  |
|deepseek-flash    |suits          |     600|          0.9333|             0.9349|blind-native  |
|deepseek-v4-pro   |chips          |     600|          0.9733|             0.9733|blind-native  |
|deepseek-v4-pro   |original       |     600|          0.9633|             0.9633|blind-native  |
|deepseek-v4-pro   |suits          |     600|          0.9583|             0.9583|blind-native  |
|gemma2-2b         |chips          |     600|          0.8633|             0.9540|blind-native  |
|gemma2-2b         |original       |     600|          0.8367|             0.9245|blind-native  |
|gemma2-2b         |suits          |     600|          0.8567|             0.9449|blind-native  |
|gpt-6-luna        |chips          |     600|          0.8917|             0.8992|blind-native  |
|gpt-6-luna        |original       |     600|          0.8867|             0.8867|blind-native  |
|gpt-6-luna        |suits          |     600|          0.8883|             0.8898|blind-native  |
|gpt-6-sol         |chips          |     600|          0.9117|             0.9132|blind-native  |
|gpt-6-sol         |original       |     600|          0.9050|             0.9065|blind-native  |
|gpt-6-sol         |suits          |     600|          0.9233|             0.9233|blind-native  |
|k3.1-pro          |chips          |     600|          0.7650|             0.7819|blind-native  |
|k3.1-pro          |original       |     600|          0.8050|             0.8104|blind-native  |
|k3.1-pro          |suits          |     600|          0.8150|             0.8274|blind-native  |
|kimi-for-coding   |chips          |     600|          0.7133|             0.7133|blind-native  |
|kimi-for-coding   |original       |     600|          0.7433|             0.7446|blind-native  |
|kimi-for-coding   |suits          |     600|          0.7033|             0.7045|blind-native  |
|qwen25-3b         |chips          |     600|          0.9883|             0.9966|blind-native  |
|qwen25-3b         |original       |     600|          0.9783|             0.9966|blind-native  |
|qwen25-3b         |suits          |     600|          0.9800|             0.9983|blind-native  |
|claude-haiku-5.5  |chips          |     600|          0.8100|             0.8265|strict-output |
|claude-haiku-5.5  |original       |     600|          0.8017|             0.8180|strict-output |
|claude-haiku-5.5  |suits          |     600|          0.8033|             0.8225|strict-output |
|claude-sonnet-5.5 |chips          |     600|          0.8850|             0.9568|strict-output |
|claude-sonnet-5.5 |original       |     600|          0.9050|             0.9526|strict-output |
|claude-sonnet-5.5 |suits          |     600|          0.9000|             0.9712|strict-output |
|deepseek-flash    |chips          |     600|          0.8883|             0.9019|strict-output |
|deepseek-flash    |original       |     600|          0.8867|             0.8971|strict-output |
|deepseek-flash    |suits          |     600|          0.9167|             0.9291|strict-output |
|deepseek-v4-pro   |chips          |     600|          0.9833|             0.9833|strict-output |
|deepseek-v4-pro   |original       |     600|          0.9617|             0.9617|strict-output |
|deepseek-v4-pro   |suits          |     600|          0.9750|             0.9750|strict-output |
|gemma2-2b         |chips          |     600|          0.8500|             0.9641|strict-output |
|gemma2-2b         |original       |     600|          0.8583|             0.9644|strict-output |
|gemma2-2b         |suits          |     600|          0.8617|             0.9736|strict-output |
|gpt-6-luna        |chips          |     600|          0.8383|             0.8397|strict-output |
|gpt-6-luna        |original       |     600|          0.8333|             0.8333|strict-output |
|gpt-6-luna        |suits          |     600|          0.8300|             0.8300|strict-output |
|gpt-6-sol         |chips          |     600|          0.8350|             0.8364|strict-output |
|gpt-6-sol         |original       |     600|          0.8350|             0.8364|strict-output |
|gpt-6-sol         |suits          |     600|          0.8500|             0.8514|strict-output |
|k3.1-pro          |chips          |     600|          0.7800|             0.7813|strict-output |
|k3.1-pro          |original       |     600|          0.7717|             0.7768|strict-output |
|k3.1-pro          |suits          |     600|          0.7767|             0.7832|strict-output |
|kimi-for-coding   |chips          |     600|          0.7183|             0.7183|strict-output |
|kimi-for-coding   |original       |     600|          0.6683|             0.6683|strict-output |
|kimi-for-coding   |suits          |     600|          0.7050|             0.7050|strict-output |
|qwen25-3b         |chips          |     600|          0.9883|             0.9933|strict-output |
|qwen25-3b         |original       |     600|          0.9850|             0.9949|strict-output |
|qwen25-3b         |suits          |     600|          0.9817|             0.9899|strict-output |

## MR 失败机制分解

|model_id          |    n| n_states| n_failures| failure_rate| protocol_failure_rate| valid_action_flip_rate| protocol_share_of_failures| valid_flip_share_of_failures|condition     |
|:-----------------|----:|--------:|----------:|------------:|---------------------:|----------------------:|--------------------------:|----------------------------:|:-------------|
|claude-haiku-5.5  | 2400|      600|        506|       0.2108|                0.0112|                 0.1996|                     0.0534|                       0.9466|blind-native  |
|claude-sonnet-5.5 | 2400|      600|       1014|       0.4225|                0.3638|                 0.0587|                     0.8609|                       0.1391|blind-native  |
|deepseek-flash    | 2400|      600|        176|       0.0733|                0.0025|                 0.0708|                     0.0341|                       0.9659|blind-native  |
|deepseek-v4-pro   | 2400|      600|        152|       0.0633|                0.0000|                 0.0633|                     0.0000|                       1.0000|blind-native  |
|gemma2-2b         | 2400|      600|        462|       0.1925|                0.0950|                 0.0975|                     0.4935|                       0.5065|blind-native  |
|gpt-6-luna        | 2400|      600|        296|       0.1233|                0.0025|                 0.1208|                     0.0203|                       0.9797|blind-native  |
|gpt-6-sol         | 2400|      600|        212|       0.0883|                0.0013|                 0.0871|                     0.0142|                       0.9858|blind-native  |
|k3.1-pro          | 2400|      600|        516|       0.2150|                0.0133|                 0.2017|                     0.0620|                       0.9380|blind-native  |
|kimi-for-coding   | 2400|      600|        688|       0.2867|                0.0013|                 0.2854|                     0.0044|                       0.9956|blind-native  |
|qwen25-3b         | 2400|      600|         85|       0.0354|                0.0192|                 0.0163|                     0.5412|                       0.4588|blind-native  |
|claude-haiku-5.5  | 2400|      600|        486|       0.2025|                0.0217|                 0.1808|                     0.1070|                       0.8930|strict-output |
|claude-sonnet-5.5 | 2400|      600|        436|       0.1817|                0.0696|                 0.1121|                     0.3830|                       0.6170|strict-output |
|deepseek-flash    | 2400|      600|        216|       0.0900|                0.0142|                 0.0758|                     0.1574|                       0.8426|strict-output |
|deepseek-v4-pro   | 2400|      600|        189|       0.0788|                0.0000|                 0.0788|                     0.0000|                       1.0000|strict-output |
|gemma2-2b         | 2400|      600|        414|       0.1725|                0.1154|                 0.0571|                     0.6691|                       0.3309|strict-output |
|gpt-6-luna        | 2400|      600|        539|       0.2246|                0.0004|                 0.2242|                     0.0019|                       0.9981|strict-output |
|gpt-6-sol         | 2400|      600|        464|       0.1933|                0.0013|                 0.1921|                     0.0065|                       0.9935|strict-output |
|k3.1-pro          | 2400|      600|        568|       0.2367|                0.0058|                 0.2308|                     0.0246|                       0.9754|strict-output |
|kimi-for-coding   | 2400|      600|        741|       0.3088|                0.0000|                 0.3088|                     0.0000|                       1.0000|strict-output |
|qwen25-3b         | 2400|      600|         85|       0.0354|                0.0096|                 0.0258|                     0.2706|                       0.7294|strict-output |

## 实际用量

|model_id          | n_calls| n_completed| n_parsed| n_truncated| n_empty| prompt_tokens| completion_tokens| reasoning_tokens| cached_tokens| reported_cost| projected_full_calls| projected_full_prompt_tokens| projected_full_completion_tokens| projected_full_reasoning_tokens| projected_full_reported_cost| off_peak_usd| peak_usd|
|:-----------------|-------:|-----------:|--------:|-----------:|-------:|-------------:|-----------------:|----------------:|-------------:|-------------:|--------------------:|----------------------------:|--------------------------------:|-------------------------------:|----------------------------:|------------:|--------:|
|claude-haiku-5.5  |    3600|        3600|     3540|           0|       0|       1603292|           2414725|          2395050|             0|        1.3540|                 3600|                      1603292|                          2414725|                         2395050|                       1.3540|           NA|       NA|
|claude-sonnet-5.5 |    3600|        3600|     3447|           0|       1|       1603292|            240900|            74845|             0|        5.5594|                 3600|                      1603292|                           240900|                           74845|                       5.5594|           NA|       NA|
|deepseek-flash    |    3600|        3600|     3565|           0|       0|       1069286|              6071|                0|        199188|            NA|                 3600|                      1069286|                             6071|                               0|                           NA|       0.1348|   0.2695|
|deepseek-v4-pro   |    3600|        3600|     3600|           0|       0|       1069286|              5501|                0|        443904|            NA|                 3600|                      1069286|                             5501|                               0|                           NA|       0.4334|   0.8668|
|gemma2-2b         |    3600|        3600|     3204|           0|       0|       1151166|             17922|                0|        568381|            NA|                 3600|                      1151166|                            17922|                               0|                           NA|           NA|       NA|
|gpt-6-luna        |    3600|        3600|     3599|           0|       0|      13512128|            486152|           460546|      12627349|            NA|                 3600|                     13512128|                           486152|                          460546|                           NA|           NA|       NA|
|gpt-6-sol         |    3600|        3600|     3597|           0|       0|       1070528|            884127|           857056|             0|            NA|                 3600|                      1070528|                           884127|                          857056|                           NA|           NA|       NA|
|k3.1-pro          |    3600|        3600|     3590|           0|       0|       1360394|            408267|           351138|        780064|            NA|                 3600|                      1360394|                           408267|                          351138|                           NA|           NA|       NA|
|kimi-for-coding   |    3600|        3600|     3600|           0|       0|       1374794|           1149833|          1087671|        688059|            NA|                 3600|                      1374794|                          1149833|                         1087671|                           NA|           NA|       NA|
|qwen25-3b         |    3600|        3600|     3575|           0|       0|       1171242|             21509|                0|        807618|            NA|                 3600|                      1171242|                            21509|                               0|                           NA|           NA|       NA|
