# invariance-hint 正式消融报告

生成时间：2026-11-11 12:42:49 CST

## 设计与审计

- 模型数：10；每模型请求数：3600；模式：full。
- 所有效果量均为 treatment − blind native，按 state × representation × repeat 配对。
- state-cluster bootstrap B=10000；每个指标的跨模型检验分别做 Holm 校正。
- 主要终点：mr_all_case；解析失败在 all-case 指标中计为失败。

|                  |model_id          | planned| completed| missing| parse_failures| truncated| empty| routing_mismatches| generation_mismatches| prompt_tokens| completion_tokens| reported_cost|
|:-----------------|:-----------------|-------:|---------:|-------:|--------------:|---------:|-----:|------------------:|---------------------:|-------------:|-----------------:|-------------:|
|qwen25-3b         |qwen25-3b         |    3600|      3600|       0|            279|         0|     0|                 NA|                    NA|       1257642|             22282|            NA|
|gemma2-2b         |gemma2-2b         |    3600|      3600|       0|            356|         0|     0|                 NA|                    NA|       1237566|             20829|            NA|
|deepseek-flash    |deepseek-flash    |    3600|      3600|       0|             14|         0|     0|                  0|                     0|       1159286|              5789|            NA|
|kimi-for-coding   |kimi-for-coding   |    3600|      3600|       0|              1|         0|     0|                  0|                     0|       1450394|           3587941|            NA|
|k3.1-pro          |k3.1-pro          |    3600|      3600|       0|              0|         0|     0|                  0|                     0|       1450394|            478241|            NA|
|gpt-6-luna        |gpt-6-luna        |    3600|      3600|       0|             22|         0|     0|                  0|                     0|       1156928|           1412474|            NA|
|gpt-6-sol         |gpt-6-sol         |    3600|      3600|       0|              3|         0|     0|                  0|                     0|       1156928|            692337|            NA|
|claude-haiku-5.5  |claude-haiku-5.5  |    3600|      3600|       0|             30|         0|     0|                  0|                     0|       1758092|           2995700|        1.6569|
|claude-sonnet-5.5 |claude-sonnet-5.5 |    3600|      3600|       0|           1230|         0|     0|                  0|                     0|       1758092|           1105777|       14.4282|
|deepseek-v4-pro   |deepseek-v4-pro   |    3600|      3600|       0|              1|         0|     0|                  0|                     0|       1159286|              5792|            NA|

## 主要配对结果

|model_id          |representation |metric      | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-----------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |suits+chips    |mr_all_case |    2400|      600|   0.9646|    0.9017|  -0.0629|       0.0119|  -0.0862|  -0.0400|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|gemma2-2b         |suits+chips    |mr_all_case |    2400|      600|   0.8075|    0.8283|   0.0208|       0.0106|   0.0000|   0.0417|  0.0506|  10000|       0.95|treatment_minus_baseline | 0.3036|
|deepseek-flash    |suits+chips    |mr_all_case |    2400|      600|   0.9267|    0.9179|  -0.0088|       0.0097|  -0.0275|   0.0108|  0.3860|  10000|       0.95|treatment_minus_baseline | 1.0000|
|kimi-for-coding   |suits+chips    |mr_all_case |    2400|      600|   0.7133|    0.6900|  -0.0233|       0.0132|  -0.0500|   0.0021|  0.0734|  10000|       0.95|treatment_minus_baseline | 0.3670|
|k3.1-pro          |suits+chips    |mr_all_case |    2400|      600|   0.7850|    0.7508|  -0.0342|       0.0130|  -0.0600|  -0.0092|  0.0092|  10000|       0.95|treatment_minus_baseline | 0.0644|
|gpt-6-luna        |suits+chips    |mr_all_case |    2400|      600|   0.8767|    0.8825|   0.0058|       0.0094|  -0.0125|   0.0242|  0.5459|  10000|       0.95|treatment_minus_baseline | 1.0000|
|gpt-6-sol         |suits+chips    |mr_all_case |    2400|      600|   0.9117|    0.9079|  -0.0037|       0.0073|  -0.0183|   0.0104|  0.6225|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-haiku-5.5  |suits+chips    |mr_all_case |    2400|      600|   0.7892|    0.7900|   0.0008|       0.0116|  -0.0208|   0.0238|  0.9449|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-sonnet-5.5 |suits+chips    |mr_all_case |    2400|      600|   0.5775|    0.4842|  -0.0933|       0.0140|  -0.1212|  -0.0663|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|deepseek-v4-pro   |suits+chips    |mr_all_case |    2400|      600|   0.9367|    0.8829|  -0.0538|       0.0115|  -0.0762|  -0.0317|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|

## 条件汇总

|model_id          |    n| n_states| label_agreement| label_agreement_conditional| parse_failure_rate| mr_all_case| mr_conditional|condition       |
|:-----------------|----:|--------:|---------------:|---------------------------:|------------------:|-----------:|--------------:|:---------------|
|claude-haiku-5.5  | 3600|      600|          0.5800|                      0.5834|             0.0058|      0.7892|         0.7981|blind-native    |
|claude-sonnet-5.5 | 3600|      600|          0.4575|                      0.6031|             0.2414|      0.5775|         0.9077|blind-native    |
|deepseek-flash    | 3600|      600|          0.6842|                      0.6853|             0.0017|      0.9267|         0.9290|blind-native    |
|deepseek-v4-pro   | 3600|      600|          0.5014|                      0.5014|             0.0000|      0.9367|         0.9367|blind-native    |
|gemma2-2b         | 3600|      600|          0.3478|                      0.3840|             0.0944|      0.8075|         0.8923|blind-native    |
|gpt-6-luna        | 3600|      600|          0.6631|                      0.6642|             0.0017|      0.8767|         0.8789|blind-native    |
|gpt-6-sol         | 3600|      600|          0.6922|                      0.6926|             0.0006|      0.9117|         0.9128|blind-native    |
|k3.1-pro          | 3600|      600|          0.6247|                      0.6298|             0.0081|      0.7850|         0.7956|blind-native    |
|kimi-for-coding   | 3600|      600|          0.6122|                      0.6126|             0.0006|      0.7133|         0.7142|blind-native    |
|qwen25-3b         | 3600|      600|          0.2781|                      0.2820|             0.0139|      0.9646|         0.9834|blind-native    |
|claude-haiku-5.5  | 3600|      600|          0.5861|                      0.5910|             0.0083|      0.7900|         0.8010|invariance-hint |
|claude-sonnet-5.5 | 3600|      600|          0.3939|                      0.5983|             0.3417|      0.4842|         0.9379|invariance-hint |
|deepseek-flash    | 3600|      600|          0.6478|                      0.6503|             0.0039|      0.9179|         0.9218|invariance-hint |
|deepseek-v4-pro   | 3600|      600|          0.5394|                      0.5396|             0.0003|      0.8829|         0.8833|invariance-hint |
|gemma2-2b         | 3600|      600|          0.3539|                      0.3927|             0.0989|      0.8283|         0.9204|invariance-hint |
|gpt-6-luna        | 3600|      600|          0.6564|                      0.6604|             0.0061|      0.8825|         0.8918|invariance-hint |
|gpt-6-sol         | 3600|      600|          0.6883|                      0.6889|             0.0008|      0.9079|         0.9091|invariance-hint |
|k3.1-pro          | 3600|      600|          0.6147|                      0.6147|             0.0000|      0.7508|         0.7508|invariance-hint |
|kimi-for-coding   | 3600|      600|          0.5892|                      0.5893|             0.0003|      0.6900|         0.6906|invariance-hint |
|qwen25-3b         | 3600|      600|          0.2656|                      0.2879|             0.0775|      0.9017|         0.9931|invariance-hint |

## 解析失败率配对差

|model_id          |representation |metric        | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-------------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |pooled         |parse_failure |    3600|      600|   0.0139|    0.0775|   0.0636|       0.0093|   0.0458|   0.0822|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|gemma2-2b         |pooled         |parse_failure |    3600|      600|   0.0944|    0.0989|   0.0044|       0.0027|   0.0000|   0.0100|  0.0826|  10000|       0.95|treatment_minus_baseline | 0.4956|
|deepseek-flash    |pooled         |parse_failure |    3600|      600|   0.0017|    0.0039|   0.0022|       0.0022|  -0.0022|   0.0067|  0.4412|  10000|       0.95|treatment_minus_baseline | 1.0000|
|kimi-for-coding   |pooled         |parse_failure |    3600|      600|   0.0006|    0.0003|  -0.0003|       0.0005|  -0.0014|   0.0006|  0.7915|  10000|       0.95|treatment_minus_baseline | 1.0000|
|k3.1-pro          |pooled         |parse_failure |    3600|      600|   0.0081|    0.0000|  -0.0081|       0.0020|  -0.0125|  -0.0044|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|gpt-6-luna        |pooled         |parse_failure |    3600|      600|   0.0017|    0.0061|   0.0044|       0.0016|   0.0017|   0.0078|  0.0014|  10000|       0.95|treatment_minus_baseline | 0.0098|
|gpt-6-sol         |pooled         |parse_failure |    3600|      600|   0.0006|    0.0008|   0.0003|       0.0005|  -0.0006|   0.0011|  0.7757|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-haiku-5.5  |pooled         |parse_failure |    3600|      600|   0.0058|    0.0083|   0.0025|       0.0021|  -0.0014|   0.0069|  0.2612|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-sonnet-5.5 |pooled         |parse_failure |    3600|      600|   0.2414|    0.3417|   0.1003|       0.0104|   0.0803|   0.1208|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|deepseek-v4-pro   |pooled         |parse_failure |    3600|      600|   0.0000|    0.0003|   0.0003|       0.0003|   0.0000|   0.0008|  0.7141|  10000|       0.95|treatment_minus_baseline | 1.0000|

## All-case MR 配对差

|model_id          |representation |metric      | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-----------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |suits+chips    |mr_all_case |    2400|      600|   0.9646|    0.9017|  -0.0629|       0.0119|  -0.0862|  -0.0400|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|gemma2-2b         |suits+chips    |mr_all_case |    2400|      600|   0.8075|    0.8283|   0.0208|       0.0106|   0.0000|   0.0417|  0.0506|  10000|       0.95|treatment_minus_baseline | 0.3036|
|deepseek-flash    |suits+chips    |mr_all_case |    2400|      600|   0.9267|    0.9179|  -0.0088|       0.0097|  -0.0275|   0.0108|  0.3860|  10000|       0.95|treatment_minus_baseline | 1.0000|
|kimi-for-coding   |suits+chips    |mr_all_case |    2400|      600|   0.7133|    0.6900|  -0.0233|       0.0132|  -0.0500|   0.0021|  0.0734|  10000|       0.95|treatment_minus_baseline | 0.3670|
|k3.1-pro          |suits+chips    |mr_all_case |    2400|      600|   0.7850|    0.7508|  -0.0342|       0.0130|  -0.0600|  -0.0092|  0.0092|  10000|       0.95|treatment_minus_baseline | 0.0644|
|gpt-6-luna        |suits+chips    |mr_all_case |    2400|      600|   0.8767|    0.8825|   0.0058|       0.0094|  -0.0125|   0.0242|  0.5459|  10000|       0.95|treatment_minus_baseline | 1.0000|
|gpt-6-sol         |suits+chips    |mr_all_case |    2400|      600|   0.9117|    0.9079|  -0.0037|       0.0073|  -0.0183|   0.0104|  0.6225|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-haiku-5.5  |suits+chips    |mr_all_case |    2400|      600|   0.7892|    0.7900|   0.0008|       0.0116|  -0.0208|   0.0238|  0.9449|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-sonnet-5.5 |suits+chips    |mr_all_case |    2400|      600|   0.5775|    0.4842|  -0.0933|       0.0140|  -0.1212|  -0.0663|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|deepseek-v4-pro   |suits+chips    |mr_all_case |    2400|      600|   0.9367|    0.8829|  -0.0538|       0.0115|  -0.0762|  -0.0317|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|

## Label agreement 配对差

|model_id          |representation |metric          | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:---------------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |pooled         |label_agreement |    3600|      600|   0.2781|    0.2656|  -0.0125|       0.0130|  -0.0378|   0.0133|  0.3516|  10000|       0.95|treatment_minus_baseline | 1.0000|
|gemma2-2b         |pooled         |label_agreement |    3600|      600|   0.3478|    0.3539|   0.0061|       0.0117|  -0.0167|   0.0292|  0.5923|  10000|       0.95|treatment_minus_baseline | 1.0000|
|deepseek-flash    |pooled         |label_agreement |    3600|      600|   0.6842|    0.6478|  -0.0364|       0.0119|  -0.0597|  -0.0133|  0.0014|  10000|       0.95|treatment_minus_baseline | 0.0112|
|kimi-for-coding   |pooled         |label_agreement |    3600|      600|   0.6122|    0.5892|  -0.0231|       0.0080|  -0.0386|  -0.0072|  0.0056|  10000|       0.95|treatment_minus_baseline | 0.0392|
|k3.1-pro          |pooled         |label_agreement |    3600|      600|   0.6247|    0.6147|  -0.0100|       0.0087|  -0.0272|   0.0069|  0.2552|  10000|       0.95|treatment_minus_baseline | 1.0000|
|gpt-6-luna        |pooled         |label_agreement |    3600|      600|   0.6631|    0.6564|  -0.0067|       0.0055|  -0.0172|   0.0042|  0.2290|  10000|       0.95|treatment_minus_baseline | 1.0000|
|gpt-6-sol         |pooled         |label_agreement |    3600|      600|   0.6922|    0.6883|  -0.0039|       0.0047|  -0.0131|   0.0053|  0.4140|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-haiku-5.5  |pooled         |label_agreement |    3600|      600|   0.5800|    0.5861|   0.0061|       0.0078|  -0.0092|   0.0211|  0.4548|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-sonnet-5.5 |pooled         |label_agreement |    3600|      600|   0.4575|    0.3939|  -0.0636|       0.0094|  -0.0822|  -0.0456|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|
|deepseek-v4-pro   |pooled         |label_agreement |    3600|      600|   0.5014|    0.5394|   0.0381|       0.0088|   0.0208|   0.0558|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|

## Conditional MR 配对差

|model_id          |representation |metric        | n_pairs| n_states| baseline| treatment| estimate| bootstrap_se| ci_lower| ci_upper| p_value| n_boot| conf_level|direction                | p_holm|
|:-----------------|:--------------|:-------------|-------:|--------:|--------:|---------:|--------:|------------:|--------:|--------:|-------:|------:|----------:|:------------------------|------:|
|qwen25-3b         |suits+chips    |mr_consistent |    2160|      553|   0.9819|    0.9931|   0.0111|       0.0049|   0.0014|   0.0207|  0.0262|  10000|       0.95|treatment_minus_baseline | 0.1834|
|gemma2-2b         |suits+chips    |mr_consistent |    2160|      540|   0.8917|    0.9204|   0.0287|       0.0112|   0.0074|   0.0509|  0.0098|  10000|       0.95|treatment_minus_baseline | 0.0784|
|deepseek-flash    |suits+chips    |mr_consistent |    2386|      598|   0.9288|    0.9216|  -0.0071|       0.0094|  -0.0256|   0.0113|  0.4548|  10000|       0.95|treatment_minus_baseline | 1.0000|
|kimi-for-coding   |suits+chips    |mr_consistent |    2395|      600|   0.7144|    0.6910|  -0.0234|       0.0132|  -0.0501|   0.0017|  0.0734|  10000|       0.95|treatment_minus_baseline | 0.4404|
|k3.1-pro          |suits+chips    |mr_consistent |    2368|      599|   0.7956|    0.7513|  -0.0443|       0.0130|  -0.0693|  -0.0190|  0.0012|  10000|       0.95|treatment_minus_baseline | 0.0108|
|gpt-6-luna        |suits+chips    |mr_consistent |    2371|      598|   0.8781|    0.8920|   0.0139|       0.0091|  -0.0034|   0.0321|  0.1288|  10000|       0.95|treatment_minus_baseline | 0.6439|
|gpt-6-sol         |suits+chips    |mr_consistent |    2394|      599|   0.9140|    0.9089|  -0.0050|       0.0073|  -0.0196|   0.0092|  0.5161|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-haiku-5.5  |suits+chips    |mr_consistent |    2353|      595|   0.7994|    0.8003|   0.0008|       0.0114|  -0.0211|   0.0233|  0.9389|  10000|       0.95|treatment_minus_baseline | 1.0000|
|claude-sonnet-5.5 |suits+chips    |mr_consistent |     994|      370|   0.9447|    0.9557|   0.0111|       0.0107|  -0.0094|   0.0327|  0.3192|  10000|       0.95|treatment_minus_baseline | 1.0000|
|deepseek-v4-pro   |suits+chips    |mr_consistent |    2399|      600|   0.9366|    0.8833|  -0.0534|       0.0115|  -0.0759|  -0.0313|  0.0002|  10000|       0.95|treatment_minus_baseline | 0.0020|

## 重复一致性

|model_id          |representation | n_pairs| repeat_all_case| repeat_conditional|condition       |
|:-----------------|:--------------|-------:|---------------:|------------------:|:---------------|
|claude-haiku-5.5  |chips          |     600|          0.8067|             0.8148|blind-native    |
|claude-haiku-5.5  |original       |     600|          0.7983|             0.8078|blind-native    |
|claude-haiku-5.5  |suits          |     600|          0.8133|             0.8202|blind-native    |
|claude-sonnet-5.5 |chips          |     600|          0.6400|             0.9576|blind-native    |
|claude-sonnet-5.5 |original       |     600|          0.6233|             0.9614|blind-native    |
|claude-sonnet-5.5 |suits          |     600|          0.6100|             0.9433|blind-native    |
|deepseek-flash    |chips          |     600|          0.9317|             0.9332|blind-native    |
|deepseek-flash    |original       |     600|          0.9367|             0.9382|blind-native    |
|deepseek-flash    |suits          |     600|          0.9333|             0.9349|blind-native    |
|deepseek-v4-pro   |chips          |     600|          0.9733|             0.9733|blind-native    |
|deepseek-v4-pro   |original       |     600|          0.9633|             0.9633|blind-native    |
|deepseek-v4-pro   |suits          |     600|          0.9583|             0.9583|blind-native    |
|gemma2-2b         |chips          |     600|          0.8633|             0.9540|blind-native    |
|gemma2-2b         |original       |     600|          0.8367|             0.9245|blind-native    |
|gemma2-2b         |suits          |     600|          0.8567|             0.9449|blind-native    |
|gpt-6-luna        |chips          |     600|          0.8917|             0.8992|blind-native    |
|gpt-6-luna        |original       |     600|          0.8867|             0.8867|blind-native    |
|gpt-6-luna        |suits          |     600|          0.8883|             0.8898|blind-native    |
|gpt-6-sol         |chips          |     600|          0.9117|             0.9132|blind-native    |
|gpt-6-sol         |original       |     600|          0.9050|             0.9065|blind-native    |
|gpt-6-sol         |suits          |     600|          0.9233|             0.9233|blind-native    |
|k3.1-pro          |chips          |     600|          0.7650|             0.7819|blind-native    |
|k3.1-pro          |original       |     600|          0.8050|             0.8104|blind-native    |
|k3.1-pro          |suits          |     600|          0.8150|             0.8274|blind-native    |
|kimi-for-coding   |chips          |     600|          0.7133|             0.7133|blind-native    |
|kimi-for-coding   |original       |     600|          0.7433|             0.7446|blind-native    |
|kimi-for-coding   |suits          |     600|          0.7033|             0.7045|blind-native    |
|qwen25-3b         |chips          |     600|          0.9883|             0.9966|blind-native    |
|qwen25-3b         |original       |     600|          0.9783|             0.9966|blind-native    |
|qwen25-3b         |suits          |     600|          0.9800|             0.9983|blind-native    |
|claude-haiku-5.5  |chips          |     600|          0.7867|             0.7906|invariance-hint |
|claude-haiku-5.5  |original       |     600|          0.7783|             0.7915|invariance-hint |
|claude-haiku-5.5  |suits          |     600|          0.7767|             0.7885|invariance-hint |
|claude-sonnet-5.5 |chips          |     600|          0.4650|             0.9555|invariance-hint |
|claude-sonnet-5.5 |original       |     600|          0.5083|             0.9531|invariance-hint |
|claude-sonnet-5.5 |suits          |     600|          0.4983|             0.9492|invariance-hint |
|deepseek-flash    |chips          |     600|          0.8633|             0.8677|invariance-hint |
|deepseek-flash    |original       |     600|          0.8733|             0.8777|invariance-hint |
|deepseek-flash    |suits          |     600|          0.8650|             0.8693|invariance-hint |
|deepseek-v4-pro   |chips          |     600|          0.9683|             0.9683|invariance-hint |
|deepseek-v4-pro   |original       |     600|          0.9533|             0.9533|invariance-hint |
|deepseek-v4-pro   |suits          |     600|          0.9417|             0.9432|invariance-hint |
|gemma2-2b         |chips          |     600|          0.8567|             0.9519|invariance-hint |
|gemma2-2b         |original       |     600|          0.8650|             0.9611|invariance-hint |
|gemma2-2b         |suits          |     600|          0.8533|             0.9464|invariance-hint |
|gpt-6-luna        |chips          |     600|          0.8583|             0.8744|invariance-hint |
|gpt-6-luna        |original       |     600|          0.8833|             0.8923|invariance-hint |
|gpt-6-luna        |suits          |     600|          0.8617|             0.8674|invariance-hint |
|gpt-6-sol         |chips          |     600|          0.9233|             0.9233|invariance-hint |
|gpt-6-sol         |original       |     600|          0.9050|             0.9065|invariance-hint |
|gpt-6-sol         |suits          |     600|          0.9117|             0.9147|invariance-hint |
|k3.1-pro          |chips          |     600|          0.7367|             0.7367|invariance-hint |
|k3.1-pro          |original       |     600|          0.7500|             0.7500|invariance-hint |
|k3.1-pro          |suits          |     600|          0.7550|             0.7550|invariance-hint |
|kimi-for-coding   |chips          |     600|          0.6783|             0.6783|invariance-hint |
|kimi-for-coding   |original       |     600|          0.7017|             0.7028|invariance-hint |
|kimi-for-coding   |suits          |     600|          0.6967|             0.6967|invariance-hint |
|qwen25-3b         |chips          |     600|          0.9083|             0.9982|invariance-hint |
|qwen25-3b         |original       |     600|          0.9183|             0.9964|invariance-hint |
|qwen25-3b         |suits          |     600|          0.9167|             0.9964|invariance-hint |

## MR 失败机制分解

|model_id          |    n| n_states| n_failures| failure_rate| protocol_failure_rate| valid_action_flip_rate| protocol_share_of_failures| valid_flip_share_of_failures|condition       |
|:-----------------|----:|--------:|----------:|------------:|---------------------:|----------------------:|--------------------------:|----------------------------:|:---------------|
|claude-haiku-5.5  | 2400|      600|        506|       0.2108|                0.0112|                 0.1996|                     0.0534|                       0.9466|blind-native    |
|claude-sonnet-5.5 | 2400|      600|       1014|       0.4225|                0.3638|                 0.0587|                     0.8609|                       0.1391|blind-native    |
|deepseek-flash    | 2400|      600|        176|       0.0733|                0.0025|                 0.0708|                     0.0341|                       0.9659|blind-native    |
|deepseek-v4-pro   | 2400|      600|        152|       0.0633|                0.0000|                 0.0633|                     0.0000|                       1.0000|blind-native    |
|gemma2-2b         | 2400|      600|        462|       0.1925|                0.0950|                 0.0975|                     0.4935|                       0.5065|blind-native    |
|gpt-6-luna        | 2400|      600|        296|       0.1233|                0.0025|                 0.1208|                     0.0203|                       0.9797|blind-native    |
|gpt-6-sol         | 2400|      600|        212|       0.0883|                0.0013|                 0.0871|                     0.0142|                       0.9858|blind-native    |
|k3.1-pro          | 2400|      600|        516|       0.2150|                0.0133|                 0.2017|                     0.0620|                       0.9380|blind-native    |
|kimi-for-coding   | 2400|      600|        688|       0.2867|                0.0013|                 0.2854|                     0.0044|                       0.9956|blind-native    |
|qwen25-3b         | 2400|      600|         85|       0.0354|                0.0192|                 0.0163|                     0.5412|                       0.4588|blind-native    |
|claude-haiku-5.5  | 2400|      600|        504|       0.2100|                0.0138|                 0.1962|                     0.0655|                       0.9345|invariance-hint |
|claude-sonnet-5.5 | 2400|      600|       1238|       0.5158|                0.4838|                 0.0321|                     0.9378|                       0.0622|invariance-hint |
|deepseek-flash    | 2400|      600|        197|       0.0821|                0.0042|                 0.0779|                     0.0508|                       0.9492|invariance-hint |
|deepseek-v4-pro   | 2400|      600|        281|       0.1171|                0.0004|                 0.1167|                     0.0036|                       0.9964|invariance-hint |
|gemma2-2b         | 2400|      600|        412|       0.1717|                0.1000|                 0.0717|                     0.5825|                       0.4175|invariance-hint |
|gpt-6-luna        | 2400|      600|        282|       0.1175|                0.0104|                 0.1071|                     0.0887|                       0.9113|invariance-hint |
|gpt-6-sol         | 2400|      600|        221|       0.0921|                0.0013|                 0.0908|                     0.0136|                       0.9864|invariance-hint |
|k3.1-pro          | 2400|      600|        598|       0.2492|                0.0000|                 0.2492|                     0.0000|                       1.0000|invariance-hint |
|kimi-for-coding   | 2400|      600|        744|       0.3100|                0.0008|                 0.3092|                     0.0027|                       0.9973|invariance-hint |
|qwen25-3b         | 2400|      600|        236|       0.0983|                0.0921|                 0.0063|                     0.9364|                       0.0636|invariance-hint |

## 实际用量

|model_id          | n_calls| n_completed| n_parsed| n_truncated| n_empty| prompt_tokens| completion_tokens| reasoning_tokens| cached_tokens| reported_cost| projected_full_calls| projected_full_prompt_tokens| projected_full_completion_tokens| projected_full_reasoning_tokens| projected_full_reported_cost| off_peak_usd| peak_usd|
|:-----------------|-------:|-----------:|--------:|-----------:|-------:|-------------:|-----------------:|----------------:|-------------:|-------------:|--------------------:|----------------------------:|--------------------------------:|-------------------------------:|----------------------------:|------------:|--------:|
|claude-haiku-5.5  |    3600|        3600|     3570|           0|       0|       1758092|           2995700|          2966688|             0|        1.6569|                 3600|                      1758092|                          2995700|                         2966688|                       1.6569|           NA|       NA|
|claude-sonnet-5.5 |    3600|        3600|     2370|           0|       0|       1758092|           1105777|            26357|             0|       14.4282|                 3600|                      1758092|                          1105777|                           26357|                      14.4282|           NA|       NA|
|deepseek-flash    |    3600|        3600|     3586|           0|       0|       1159286|              5789|                0|        231035|            NA|                 3600|                      1159286|                             5789|                               0|                           NA|       0.1434|   0.2868|
|deepseek-v4-pro   |    3600|        3600|     3599|           0|       0|       1159286|              5792|                0|        459776|            NA|                 3600|                      1159286|                             5792|                               0|                           NA|       0.4833|   0.9665|
|gemma2-2b         |    3600|        3600|     3244|           0|       0|       1237566|             20829|                0|        611581|            NA|                 3600|                      1237566|                            20829|                               0|                           NA|           NA|       NA|
|gpt-6-luna        |    3600|        3600|     3578|           0|       0|       1156928|           1412474|          1381763|             0|            NA|                 3600|                      1156928|                          1412474|                         1381763|                           NA|           NA|       NA|
|gpt-6-sol         |    3600|        3600|     3597|           0|       0|       1156928|            692337|           661576|             0|            NA|                 3600|                      1156928|                           692337|                          661576|                           NA|           NA|       NA|
|k3.1-pro          |    3600|        3600|     3600|           0|       0|       1450394|            478241|           420769|       1032095|            NA|                 3600|                      1450394|                           478241|                          420769|                           NA|           NA|       NA|
|kimi-for-coding   |    3600|        3600|     3599|           0|       0|       1450394|           3587941|          3525069|        731538|            NA|                 3600|                      1450394|                          3587941|                         3525069|                           NA|           NA|       NA|
|qwen25-3b         |    3600|        3600|     3321|           0|       0|       1257642|             22282|                0|        850519|            NA|                 3600|                      1257642|                            22282|                               0|                           NA|           NA|       NA|
