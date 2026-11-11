# Metamorphic Reliability of LLM Poker Decisions

Reproduction materials for **“Consistency Is Not Competence: Metamorphic Reliability of Large Language Model Poker Decisions”** by Wenhan Zhang and Xiaojun Zhu.

The study evaluates ten LLM configurations on 600 stratified PokerBench states using original, suit-permuted, and chip-scaled representations with two repeated calls. It jointly measures PokerBench label agreement, output validity, repeated-call agreement, and metamorphic consistency. Two paired prompt interventions add an invariance hint and a strict-output condition.

## Repository contents

- `R/`: parsing, semantic transformations, metrics, statistical analysis, and figure/table generation.
- `scripts/`: experiment, reporting, asset-generation, and audit scripts.
- `tests/testthat/`: regression tests for the analysis and execution code.
- `data/experiment/`: fixed primary-experiment matrices, calibration design, and ablation matrices.
- `data/raw/pokerbench/provenance.csv`: upstream URLs, retrieval dates, sizes, and SHA-256 hashes. The original PokerBench data files are not redistributed here.
- `data/derived/main_native/`: final row-level results and statistical CSV files for the 36,000-decision primary experiment.
- `data/derived/ablation/`: final row-level results and statistical CSV files for the 36,000-decision invariance-hint and 18,000-decision strict-output experiments.
- `renv.lock` and `DESCRIPTION`: R package metadata and locked dependencies.

Manuscript sources, compiled PDFs, and generated paper assets are maintained separately and are not included in this repository.

## Rebuild the analysis assets and verify the repository

The included CSV files are sufficient to regenerate the analysis figures and tables and run the tests without API credentials.

The analyses were run with R 4.6.1 on Windows. From the repository root:

```r
install.packages("renv")
renv::restore()
```

Then run:

```sh
Rscript scripts/build_tog_assets.R
Rscript -e "testthat::test_dir('tests/testthat', reporter='summary')"
```

## Execution records and scope

The API execution scripts are included to document the full protocol. Raw JSONL checkpoints, local model binaries, installed packages, toolchains, logs, and unrelated pilot artifacts are not included. Re-running hosted-model calls requires users' own credentials and may incur costs; no credentials are needed for the asset-generation and testing workflow above.

PokerBench label agreement is a reference-label metric, not an estimate of expected value or game-theoretic optimality. Model comparisons apply to the measured model–prompt–decoding–service configurations.

## License

The repository materials are licensed under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/), subject to the upstream PokerBench data's own terms. See `LICENSE`.
