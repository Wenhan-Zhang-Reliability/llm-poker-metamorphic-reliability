# 十模型主实验机制分析

生成时间：2026-11-11 12:53:26 CST

## 数据与方法

- 使用最终 36,000 条结果；动作分布只统计 original 条件下的有效模型输出，标签分布使用全部 original 状态。
- MR failure 被互斥分解为 protocol failure 与 valid action flip；两者之和等于 all-case MR failure。
- 同输入重复调用使用相同分解，但它与跨变换 MR failure 是两套平行指标，不相加。
- 状态特征置信区间使用按街道分层的 state-cluster bootstrap，B=10000；共享原始响应用响应簇稳健 logistic 回归处理。

## 主要机制发现

- Qwen2.5-3B 在 original 有效输出中最常选择 **bet_or_raise**（85.5%），动作 Shannon 熵为 0.537。
- Sonnet 的变换后 MR failure 为 42.2%，其中协议失败占总失败 86.1%，有效动作翻转占 13.9%。
- 有效跨变换动作翻转率最高的是 **kimi-for-coding**（28.5%）。
- 有效同输入重复动作翻转率最高的是 **kimi-for-coding**（27.9%）。

## Original 条件动作熵

|   |model_id          |source           | n_total| shannon_entropy|
|:--|:-----------------|:----------------|-------:|---------------:|
|1  |claude-haiku-5.5  |model            |    1192|           1.327|
|6  |claude-haiku-5.5  |pokerbench_label |    1200|           1.386|
|11 |claude-sonnet-5.5 |model            |     905|           1.315|
|16 |claude-sonnet-5.5 |pokerbench_label |    1200|           1.386|
|21 |deepseek-flash    |model            |    1198|           1.347|
|26 |deepseek-flash    |pokerbench_label |    1200|           1.386|
|31 |deepseek-v4-pro   |model            |    1200|           1.106|
|36 |deepseek-v4-pro   |pokerbench_label |    1200|           1.386|
|41 |gemma2-2b         |model            |    1086|           1.110|
|46 |gemma2-2b         |pokerbench_label |    1200|           1.386|
|51 |gpt-6-luna        |model            |    1200|           1.354|
|56 |gpt-6-luna        |pokerbench_label |    1200|           1.386|
|61 |gpt-6-sol         |model            |    1199|           1.375|
|66 |gpt-6-sol         |pokerbench_label |    1200|           1.386|
|71 |k3.1-pro          |model            |    1196|           1.352|
|76 |k3.1-pro          |pokerbench_label |    1200|           1.386|
|81 |kimi-for-coding   |model            |    1199|           1.342|
|86 |kimi-for-coding   |pokerbench_label |    1200|           1.386|
|91 |qwen25-3b         |model            |    1180|           0.537|
|96 |qwen25-3b         |pokerbench_label |    1200|           1.386|

## Original 条件动作分布

|model_id          |phase |evaluation_at |source           |action_class |    n| n_total| proportion| shannon_entropy|
|:-----------------|:-----|:-------------|:----------------|:------------|----:|-------:|----------:|---------------:|
|claude-haiku-5.5  |all   |all           |model            |fold         |  242|    1192|      0.203|           1.327|
|claude-haiku-5.5  |all   |all           |model            |call         |  376|    1192|      0.315|           1.327|
|claude-haiku-5.5  |all   |all           |model            |check        |  130|    1192|      0.109|           1.327|
|claude-haiku-5.5  |all   |all           |model            |bet_or_raise |  437|    1192|      0.367|           1.327|
|claude-haiku-5.5  |all   |all           |model            |allin        |    7|    1192|      0.006|           1.327|
|claude-haiku-5.5  |all   |all           |pokerbench_label |fold         |  302|    1200|      0.252|           1.386|
|claude-haiku-5.5  |all   |all           |pokerbench_label |call         |  302|    1200|      0.252|           1.386|
|claude-haiku-5.5  |all   |all           |pokerbench_label |check        |  298|    1200|      0.248|           1.386|
|claude-haiku-5.5  |all   |all           |pokerbench_label |bet_or_raise |  298|    1200|      0.248|           1.386|
|claude-haiku-5.5  |all   |all           |pokerbench_label |allin        |    0|    1200|      0.000|           1.386|
|claude-sonnet-5.5 |all   |all           |model            |fold         |  158|     905|      0.175|           1.315|
|claude-sonnet-5.5 |all   |all           |model            |call         |  356|     905|      0.393|           1.315|
|claude-sonnet-5.5 |all   |all           |model            |check        |  111|     905|      0.123|           1.315|
|claude-sonnet-5.5 |all   |all           |model            |bet_or_raise |  276|     905|      0.305|           1.315|
|claude-sonnet-5.5 |all   |all           |model            |allin        |    4|     905|      0.004|           1.315|
|claude-sonnet-5.5 |all   |all           |pokerbench_label |fold         |  302|    1200|      0.252|           1.386|
|claude-sonnet-5.5 |all   |all           |pokerbench_label |call         |  302|    1200|      0.252|           1.386|
|claude-sonnet-5.5 |all   |all           |pokerbench_label |check        |  298|    1200|      0.248|           1.386|
|claude-sonnet-5.5 |all   |all           |pokerbench_label |bet_or_raise |  298|    1200|      0.248|           1.386|
|claude-sonnet-5.5 |all   |all           |pokerbench_label |allin        |    0|    1200|      0.000|           1.386|
|deepseek-flash    |all   |all           |model            |fold         |  374|    1198|      0.312|           1.347|
|deepseek-flash    |all   |all           |model            |call         |  380|    1198|      0.317|           1.347|
|deepseek-flash    |all   |all           |model            |check        |  296|    1198|      0.247|           1.347|
|deepseek-flash    |all   |all           |model            |bet_or_raise |  144|    1198|      0.120|           1.347|
|deepseek-flash    |all   |all           |model            |allin        |    4|    1198|      0.003|           1.347|
|deepseek-flash    |all   |all           |pokerbench_label |fold         |  302|    1200|      0.252|           1.386|
|deepseek-flash    |all   |all           |pokerbench_label |call         |  302|    1200|      0.252|           1.386|
|deepseek-flash    |all   |all           |pokerbench_label |check        |  298|    1200|      0.248|           1.386|
|deepseek-flash    |all   |all           |pokerbench_label |bet_or_raise |  298|    1200|      0.248|           1.386|
|deepseek-flash    |all   |all           |pokerbench_label |allin        |    0|    1200|      0.000|           1.386|
|deepseek-v4-pro   |all   |all           |model            |fold         |   47|    1200|      0.039|           1.106|
|deepseek-v4-pro   |all   |all           |model            |call         |  707|    1200|      0.589|           1.106|
|deepseek-v4-pro   |all   |all           |model            |check        |  185|    1200|      0.154|           1.106|
|deepseek-v4-pro   |all   |all           |model            |bet_or_raise |  246|    1200|      0.205|           1.106|
|deepseek-v4-pro   |all   |all           |model            |allin        |   15|    1200|      0.013|           1.106|
|deepseek-v4-pro   |all   |all           |pokerbench_label |fold         |  302|    1200|      0.252|           1.386|
|deepseek-v4-pro   |all   |all           |pokerbench_label |call         |  302|    1200|      0.252|           1.386|
|deepseek-v4-pro   |all   |all           |pokerbench_label |check        |  298|    1200|      0.248|           1.386|
|deepseek-v4-pro   |all   |all           |pokerbench_label |bet_or_raise |  298|    1200|      0.248|           1.386|
|deepseek-v4-pro   |all   |all           |pokerbench_label |allin        |    0|    1200|      0.000|           1.386|
|gemma2-2b         |all   |all           |model            |fold         |  202|    1086|      0.186|           1.110|
|gemma2-2b         |all   |all           |model            |call         |  333|    1086|      0.307|           1.110|
|gemma2-2b         |all   |all           |model            |check        |    0|    1086|      0.000|           1.110|
|gemma2-2b         |all   |all           |model            |bet_or_raise |  527|    1086|      0.485|           1.110|
|gemma2-2b         |all   |all           |model            |allin        |   24|    1086|      0.022|           1.110|
|gemma2-2b         |all   |all           |pokerbench_label |fold         |  302|    1200|      0.252|           1.386|
|gemma2-2b         |all   |all           |pokerbench_label |call         |  302|    1200|      0.252|           1.386|
|gemma2-2b         |all   |all           |pokerbench_label |check        |  298|    1200|      0.248|           1.386|
|gemma2-2b         |all   |all           |pokerbench_label |bet_or_raise |  298|    1200|      0.248|           1.386|
|gemma2-2b         |all   |all           |pokerbench_label |allin        |    0|    1200|      0.000|           1.386|
|gpt-6-luna        |all   |all           |model            |fold         |  433|    1200|      0.361|           1.354|
|gpt-6-luna        |all   |all           |model            |call         |  278|    1200|      0.232|           1.354|
|gpt-6-luna        |all   |all           |model            |check        |  256|    1200|      0.213|           1.354|
|gpt-6-luna        |all   |all           |model            |bet_or_raise |  233|    1200|      0.194|           1.354|
|gpt-6-luna        |all   |all           |model            |allin        |    0|    1200|      0.000|           1.354|
|gpt-6-luna        |all   |all           |pokerbench_label |fold         |  302|    1200|      0.252|           1.386|
|gpt-6-luna        |all   |all           |pokerbench_label |call         |  302|    1200|      0.252|           1.386|
|gpt-6-luna        |all   |all           |pokerbench_label |check        |  298|    1200|      0.248|           1.386|
|gpt-6-luna        |all   |all           |pokerbench_label |bet_or_raise |  298|    1200|      0.248|           1.386|
|gpt-6-luna        |all   |all           |pokerbench_label |allin        |    0|    1200|      0.000|           1.386|
|gpt-6-sol         |all   |all           |model            |fold         |  400|    1199|      0.334|           1.375|
|gpt-6-sol         |all   |all           |model            |call         |  288|    1199|      0.240|           1.375|
|gpt-6-sol         |all   |all           |model            |check        |  226|    1199|      0.188|           1.375|
|gpt-6-sol         |all   |all           |model            |bet_or_raise |  283|    1199|      0.236|           1.375|
|gpt-6-sol         |all   |all           |model            |allin        |    2|    1199|      0.002|           1.375|
|gpt-6-sol         |all   |all           |pokerbench_label |fold         |  302|    1200|      0.252|           1.386|
|gpt-6-sol         |all   |all           |pokerbench_label |call         |  302|    1200|      0.252|           1.386|
|gpt-6-sol         |all   |all           |pokerbench_label |check        |  298|    1200|      0.248|           1.386|
|gpt-6-sol         |all   |all           |pokerbench_label |bet_or_raise |  298|    1200|      0.248|           1.386|
|gpt-6-sol         |all   |all           |pokerbench_label |allin        |    0|    1200|      0.000|           1.386|
|k3.1-pro          |all   |all           |model            |fold         |  390|    1196|      0.326|           1.352|
|k3.1-pro          |all   |all           |model            |call         |  274|    1196|      0.229|           1.352|
|k3.1-pro          |all   |all           |model            |check        |  169|    1196|      0.141|           1.352|
|k3.1-pro          |all   |all           |model            |bet_or_raise |  361|    1196|      0.302|           1.352|
|k3.1-pro          |all   |all           |model            |allin        |    2|    1196|      0.002|           1.352|
|k3.1-pro          |all   |all           |pokerbench_label |fold         |  302|    1200|      0.252|           1.386|
|k3.1-pro          |all   |all           |pokerbench_label |call         |  302|    1200|      0.252|           1.386|
|k3.1-pro          |all   |all           |pokerbench_label |check        |  298|    1200|      0.248|           1.386|
|k3.1-pro          |all   |all           |pokerbench_label |bet_or_raise |  298|    1200|      0.248|           1.386|
|k3.1-pro          |all   |all           |pokerbench_label |allin        |    0|    1200|      0.000|           1.386|
|kimi-for-coding   |all   |all           |model            |fold         |  327|    1199|      0.273|           1.342|
|kimi-for-coding   |all   |all           |model            |call         |  295|    1199|      0.246|           1.342|
|kimi-for-coding   |all   |all           |model            |check        |  137|    1199|      0.114|           1.342|
|kimi-for-coding   |all   |all           |model            |bet_or_raise |  434|    1199|      0.362|           1.342|
|kimi-for-coding   |all   |all           |model            |allin        |    6|    1199|      0.005|           1.342|
|kimi-for-coding   |all   |all           |pokerbench_label |fold         |  302|    1200|      0.252|           1.386|
|kimi-for-coding   |all   |all           |pokerbench_label |call         |  302|    1200|      0.252|           1.386|
|kimi-for-coding   |all   |all           |pokerbench_label |check        |  298|    1200|      0.248|           1.386|
|kimi-for-coding   |all   |all           |pokerbench_label |bet_or_raise |  298|    1200|      0.248|           1.386|
|kimi-for-coding   |all   |all           |pokerbench_label |allin        |    0|    1200|      0.000|           1.386|
|qwen25-3b         |all   |all           |model            |fold         |  108|    1180|      0.092|           0.537|
|qwen25-3b         |all   |all           |model            |call         |   49|    1180|      0.042|           0.537|
|qwen25-3b         |all   |all           |model            |check        |    0|    1180|      0.000|           0.537|
|qwen25-3b         |all   |all           |model            |bet_or_raise | 1009|    1180|      0.855|           0.537|
|qwen25-3b         |all   |all           |model            |allin        |   14|    1180|      0.012|           0.537|
|qwen25-3b         |all   |all           |pokerbench_label |fold         |  302|    1200|      0.252|           1.386|
|qwen25-3b         |all   |all           |pokerbench_label |call         |  302|    1200|      0.252|           1.386|
|qwen25-3b         |all   |all           |pokerbench_label |check        |  298|    1200|      0.248|           1.386|
|qwen25-3b         |all   |all           |pokerbench_label |bet_or_raise |  298|    1200|      0.248|           1.386|
|qwen25-3b         |all   |all           |pokerbench_label |allin        |    0|    1200|      0.000|           1.386|

## 跨变换 MR failure 分解：按模型

|model_id          |    n| n_states| n_failures| failure_rate| protocol_failure_rate| valid_action_flip_rate| protocol_share_of_failures| valid_flip_share_of_failures|
|:-----------------|----:|--------:|----------:|------------:|---------------------:|----------------------:|--------------------------:|----------------------------:|
|claude-haiku-5.5  | 2400|      600|        506|        0.211|                 0.011|                  0.200|                      0.053|                        0.947|
|claude-sonnet-5.5 | 2400|      600|       1014|        0.422|                 0.364|                  0.059|                      0.861|                        0.139|
|deepseek-flash    | 2400|      600|        176|        0.073|                 0.002|                  0.071|                      0.034|                        0.966|
|deepseek-v4-pro   | 2400|      600|        152|        0.063|                 0.000|                  0.063|                      0.000|                        1.000|
|gemma2-2b         | 2400|      600|        462|        0.192|                 0.095|                  0.098|                      0.494|                        0.506|
|gpt-6-luna        | 2400|      600|        296|        0.123|                 0.002|                  0.121|                      0.020|                        0.980|
|gpt-6-sol         | 2400|      600|        212|        0.088|                 0.001|                  0.087|                      0.014|                        0.986|
|k3.1-pro          | 2400|      600|        516|        0.215|                 0.013|                  0.202|                      0.062|                        0.938|
|kimi-for-coding   | 2400|      600|        688|        0.287|                 0.001|                  0.285|                      0.004|                        0.996|
|qwen25-3b         | 2400|      600|         85|        0.035|                 0.019|                  0.016|                      0.541|                        0.459|

## 跨变换 MR failure 分解：按模型与表示

|model_id          |representation |    n| n_states| n_failures| failure_rate| protocol_failure_rate| valid_action_flip_rate| protocol_share_of_failures| valid_flip_share_of_failures|
|:-----------------|:--------------|----:|--------:|----------:|------------:|---------------------:|----------------------:|--------------------------:|----------------------------:|
|claude-haiku-5.5  |chips          | 1200|      600|        253|        0.211|                 0.012|                  0.199|                      0.055|                        0.945|
|claude-haiku-5.5  |suits          | 1200|      600|        253|        0.211|                 0.011|                  0.200|                      0.051|                        0.949|
|claude-sonnet-5.5 |chips          | 1200|      600|        504|        0.420|                 0.358|                  0.062|                      0.853|                        0.147|
|claude-sonnet-5.5 |suits          | 1200|      600|        510|        0.425|                 0.369|                  0.056|                      0.869|                        0.131|
|deepseek-flash    |chips          | 1200|      600|         79|        0.066|                 0.003|                  0.062|                      0.051|                        0.949|
|deepseek-flash    |suits          | 1200|      600|         97|        0.081|                 0.002|                  0.079|                      0.021|                        0.979|
|deepseek-v4-pro   |chips          | 1200|      600|         74|        0.062|                 0.000|                  0.062|                      0.000|                        1.000|
|deepseek-v4-pro   |suits          | 1200|      600|         78|        0.065|                 0.000|                  0.065|                      0.000|                        1.000|
|gemma2-2b         |chips          | 1200|      600|        233|        0.194|                 0.095|                  0.099|                      0.489|                        0.511|
|gemma2-2b         |suits          | 1200|      600|        229|        0.191|                 0.095|                  0.096|                      0.498|                        0.502|
|gpt-6-luna        |chips          | 1200|      600|        139|        0.116|                 0.004|                  0.112|                      0.036|                        0.964|
|gpt-6-luna        |suits          | 1200|      600|        157|        0.131|                 0.001|                  0.130|                      0.006|                        0.994|
|gpt-6-sol         |chips          | 1200|      600|        107|        0.089|                 0.002|                  0.088|                      0.019|                        0.981|
|gpt-6-sol         |suits          | 1200|      600|        105|        0.088|                 0.001|                  0.087|                      0.010|                        0.990|
|k3.1-pro          |chips          | 1200|      600|        268|        0.223|                 0.016|                  0.208|                      0.071|                        0.929|
|k3.1-pro          |suits          | 1200|      600|        248|        0.207|                 0.011|                  0.196|                      0.052|                        0.948|
|kimi-for-coding   |chips          | 1200|      600|        345|        0.288|                 0.001|                  0.287|                      0.003|                        0.997|
|kimi-for-coding   |suits          | 1200|      600|        343|        0.286|                 0.002|                  0.284|                      0.006|                        0.994|
|qwen25-3b         |chips          | 1200|      600|         57|        0.048|                 0.019|                  0.028|                      0.404|                        0.596|
|qwen25-3b         |suits          | 1200|      600|         28|        0.023|                 0.019|                  0.004|                      0.821|                        0.179|

## 同输入重复 failure 分解：按模型

|model_id          |    n| n_states| n_failures| failure_rate| protocol_failure_rate| valid_action_flip_rate| protocol_share_of_failures| valid_flip_share_of_failures|
|:-----------------|----:|--------:|----------:|------------:|---------------------:|----------------------:|--------------------------:|----------------------------:|
|claude-haiku-5.5  | 1800|      600|        349|        0.194|                 0.010|                  0.184|                      0.052|                        0.948|
|claude-sonnet-5.5 | 1800|      600|        676|        0.376|                 0.346|                  0.030|                      0.920|                        0.080|
|deepseek-flash    | 1800|      600|        119|        0.066|                 0.002|                  0.064|                      0.025|                        0.975|
|deepseek-v4-pro   | 1800|      600|         63|        0.035|                 0.000|                  0.035|                      0.000|                        1.000|
|gemma2-2b         | 1800|      600|        266|        0.148|                 0.094|                  0.053|                      0.639|                        0.361|
|gpt-6-luna        | 1800|      600|        200|        0.111|                 0.003|                  0.108|                      0.030|                        0.970|
|gpt-6-sol         | 1800|      600|        156|        0.087|                 0.001|                  0.086|                      0.013|                        0.987|
|k3.1-pro          | 1800|      600|        369|        0.205|                 0.014|                  0.191|                      0.070|                        0.930|
|kimi-for-coding   | 1800|      600|        504|        0.280|                 0.001|                  0.279|                      0.004|                        0.996|
|qwen25-3b         | 1800|      600|         32|        0.018|                 0.015|                  0.003|                      0.844|                        0.156|

## 按模型与街道的 MR failure

|model_id          |phase    |evaluation_at |   n| n_states| n_failures| failure_rate| protocol_failure_rate| valid_action_flip_rate| protocol_share_of_failures| valid_flip_share_of_failures|
|:-----------------|:--------|:-------------|---:|--------:|----------:|------------:|---------------------:|----------------------:|--------------------------:|----------------------------:|
|claude-haiku-5.5  |postflop |Flop          | 608|      152|        135|        0.222|                 0.000|                  0.222|                      0.000|                        1.000|
|claude-haiku-5.5  |postflop |River         | 592|      148|        129|        0.218|                 0.000|                  0.218|                      0.000|                        1.000|
|claude-haiku-5.5  |postflop |Turn          | 600|      150|        127|        0.212|                 0.000|                  0.212|                      0.000|                        1.000|
|claude-haiku-5.5  |preflop  |Preflop       | 600|      150|        115|        0.192|                 0.045|                  0.147|                      0.235|                        0.765|
|claude-sonnet-5.5 |postflop |Flop          | 608|      152|        226|        0.372|                 0.276|                  0.095|                      0.743|                        0.257|
|claude-sonnet-5.5 |postflop |River         | 592|      148|        342|        0.578|                 0.537|                  0.041|                      0.930|                        0.070|
|claude-sonnet-5.5 |postflop |Turn          | 600|      150|        264|        0.440|                 0.382|                  0.058|                      0.867|                        0.133|
|claude-sonnet-5.5 |preflop  |Preflop       | 600|      150|        182|        0.303|                 0.263|                  0.040|                      0.868|                        0.132|
|deepseek-flash    |postflop |Flop          | 608|      152|         47|        0.077|                 0.000|                  0.077|                      0.000|                        1.000|
|deepseek-flash    |postflop |River         | 592|      148|         26|        0.044|                 0.000|                  0.044|                      0.000|                        1.000|
|deepseek-flash    |postflop |Turn          | 600|      150|         53|        0.088|                 0.000|                  0.088|                      0.000|                        1.000|
|deepseek-flash    |preflop  |Preflop       | 600|      150|         50|        0.083|                 0.010|                  0.073|                      0.120|                        0.880|
|deepseek-v4-pro   |postflop |Flop          | 608|      152|         49|        0.081|                 0.000|                  0.081|                      0.000|                        1.000|
|deepseek-v4-pro   |postflop |River         | 592|      148|         32|        0.054|                 0.000|                  0.054|                      0.000|                        1.000|
|deepseek-v4-pro   |postflop |Turn          | 600|      150|         36|        0.060|                 0.000|                  0.060|                      0.000|                        1.000|
|deepseek-v4-pro   |preflop  |Preflop       | 600|      150|         35|        0.058|                 0.000|                  0.058|                      0.000|                        1.000|
|gemma2-2b         |postflop |Flop          | 608|      152|        111|        0.183|                 0.000|                  0.183|                      0.000|                        1.000|
|gemma2-2b         |postflop |River         | 592|      148|         50|        0.084|                 0.034|                  0.051|                      0.400|                        0.600|
|gemma2-2b         |postflop |Turn          | 600|      150|         65|        0.108|                 0.000|                  0.108|                      0.000|                        1.000|
|gemma2-2b         |preflop  |Preflop       | 600|      150|        236|        0.393|                 0.347|                  0.047|                      0.881|                        0.119|
|gpt-6-luna        |postflop |Flop          | 608|      152|         77|        0.127|                 0.000|                  0.127|                      0.000|                        1.000|
|gpt-6-luna        |postflop |River         | 592|      148|         65|        0.110|                 0.000|                  0.110|                      0.000|                        1.000|
|gpt-6-luna        |postflop |Turn          | 600|      150|         95|        0.158|                 0.000|                  0.158|                      0.000|                        1.000|
|gpt-6-luna        |preflop  |Preflop       | 600|      150|         59|        0.098|                 0.010|                  0.088|                      0.102|                        0.898|
|gpt-6-sol         |postflop |Flop          | 608|      152|         43|        0.071|                 0.000|                  0.071|                      0.000|                        1.000|
|gpt-6-sol         |postflop |River         | 592|      148|         48|        0.081|                 0.002|                  0.079|                      0.021|                        0.979|
|gpt-6-sol         |postflop |Turn          | 600|      150|         59|        0.098|                 0.003|                  0.095|                      0.034|                        0.966|
|gpt-6-sol         |preflop  |Preflop       | 600|      150|         62|        0.103|                 0.000|                  0.103|                      0.000|                        1.000|
|k3.1-pro          |postflop |Flop          | 608|      152|        136|        0.224|                 0.005|                  0.219|                      0.022|                        0.978|
|k3.1-pro          |postflop |River         | 592|      148|        151|        0.255|                 0.012|                  0.243|                      0.046|                        0.954|
|k3.1-pro          |postflop |Turn          | 600|      150|        147|        0.245|                 0.020|                  0.225|                      0.082|                        0.918|
|k3.1-pro          |preflop  |Preflop       | 600|      150|         82|        0.137|                 0.017|                  0.120|                      0.122|                        0.878|
|kimi-for-coding   |postflop |Flop          | 608|      152|        197|        0.324|                 0.000|                  0.324|                      0.000|                        1.000|
|kimi-for-coding   |postflop |River         | 592|      148|        158|        0.267|                 0.002|                  0.265|                      0.006|                        0.994|
|kimi-for-coding   |postflop |Turn          | 600|      150|        201|        0.335|                 0.000|                  0.335|                      0.000|                        1.000|
|kimi-for-coding   |preflop  |Preflop       | 600|      150|        132|        0.220|                 0.003|                  0.217|                      0.015|                        0.985|
|qwen25-3b         |postflop |Flop          | 608|      152|         18|        0.030|                 0.000|                  0.030|                      0.000|                        1.000|
|qwen25-3b         |postflop |River         | 592|      148|         51|        0.086|                 0.078|                  0.008|                      0.902|                        0.098|
|qwen25-3b         |postflop |Turn          | 600|      150|         15|        0.025|                 0.000|                  0.025|                      0.000|                        1.000|
|qwen25-3b         |preflop  |Preflop       | 600|      150|          1|        0.002|                 0.000|                  0.002|                      0.000|                        1.000|

## MR failure 的原始响应簇稳健 logistic 模型

|                          |term                      | odds_ratio| or_ci_lower| or_ci_upper| p_value|singular |warnings |
|:-------------------------|:-------------------------|----------:|-----------:|-----------:|-------:|:--------|:--------|
|(Intercept)               |(Intercept)               |     0.0547|      0.0048|      0.6227|  0.0192|FALSE    |         |
|model_idclaude-sonnet-5.5 |model_idclaude-sonnet-5.5 |     2.8206|      1.1987|      6.6374|  0.0175|FALSE    |         |
|model_iddeepseek-flash    |model_iddeepseek-flash    |     0.2906|      0.0139|      6.0809|  0.4257|FALSE    |         |
|model_iddeepseek-v4-pro   |model_iddeepseek-v4-pro   |     0.2479|      0.0035|     17.7928|  0.5224|FALSE    |         |
|model_idgemma2-2b         |model_idgemma2-2b         |     0.8900|      0.3085|      2.5675|  0.8294|FALSE    |         |
|model_idgpt-6-luna        |model_idgpt-6-luna        |     0.5202|      0.1033|      2.6189|  0.4281|FALSE    |         |
|model_idgpt-6-sol         |model_idgpt-6-sol         |     0.3565|      0.0304|      4.1840|  0.4117|FALSE    |         |
|model_idk3.1-pro          |model_idk3.1-pro          |     1.0258|      0.3708|      2.8375|  0.9609|FALSE    |         |
|model_idkimi-for-coding   |model_idkimi-for-coding   |     1.5202|      0.6265|      3.6889|  0.3544|FALSE    |         |
|model_idqwen25-3b         |model_idqwen25-3b         |     0.1341|      0.0000|    543.7996|  0.6355|FALSE    |         |
|representationchips       |representationchips       |     1.0073|      0.6112|      1.6602|  0.9772|FALSE    |         |
|evaluation_atPreflop      |evaluation_atPreflop      |     0.9609|      0.2989|      3.0887|  0.9466|FALSE    |         |
|evaluation_atRiver        |evaluation_atRiver        |     1.1676|      0.3219|      4.2352|  0.8137|FALSE    |         |
|evaluation_atTurn         |evaluation_atTurn         |     0.9776|      0.3392|      2.8178|  0.9665|FALSE    |         |
|legal_action_count        |legal_action_count        |     1.7131|      0.8102|      3.6222|  0.1588|FALSE    |         |

完整状态特征表和 bootstrap 置信区间见 `failure_by_state_features.csv` 与 `failure_by_state_features_bootstrap.csv`。
