# Metamorphic Reliability Testing of LLM Decision Agents

Reproduction materials for **“Metamorphic Reliability Testing of Large Language Model Decision Agents: Separating Protocol Failure, Action Flipping, Policy Contraction, and Serving Drift”** by Wenhan Zhang, Siyan Ju, and Xiaojun Zhu.

The project evaluates executable structured decisions using exact game-semantic transformations, discrete legal-action parsing, unchanged-input repeats, legal-menu diagnostics, prompt interventions, interface changes, and longitudinal serving telemetry. PokerBench labels are reference labels, not expected-value or game-theoretic-optimality estimates.

## Empirical corpus

The frozen study contains **157,200 decisions**:

| Suite | Decisions | States | Models | Purpose |
|---|---:|---:|---:|---|
| Primary blind-native | 36,000 | 600 | 10 | Construct separation and state drivers |
| Invariance hint | 36,000 | 600 | 10 | Declarative invariance intervention |
| Strict output | 36,000 | 600 | 10 | Symmetric output-contract intervention |
| Interface/serialization | 42,000 | 600 | 5 | Compact, reversed-key JSON, and native prompts |
| Multi-transformation sensitivity | 7,200 | 120 | 5 | State-interleaved transformation coverage |

## Repository contents

- `R/`: parsing, exact transformations, reliability metrics, bootstrap and sandwich inference, revision analyses, matched-120-state triangulation, and IST figures.
- `scripts/`: experiment execution, Phase 1/2 analysis, IST asset generation, and submission audit scripts.
- `tests/testthat/`: regression tests for execution, statistics, saved results, and IST assets.
- `data/experiment/`: fixed experiment matrices and the 120-state sensitivity design.
- `data/raw/pokerbench/provenance.csv`: upstream URLs, retrieval dates, sizes, and SHA-256 hashes. Original PokerBench data are not redistributed.
- `data/derived/main_native/` and `data/derived/ablation/`: final primary and intervention results.
- `data/derived/revision/`: Phase 1/2 canonical CSVs, sensitivity outputs, cross-occasion triangulation, telemetry drift, corpus summary, and SHA-256 manifest.
- `renv.lock` and `DESCRIPTION`: R package metadata and locked dependencies.

## Reproduction and verification

The analyses were run with R 4.6.1 on Windows. Install dependencies with:

```r
install.packages("renv")
renv::restore()
```

Run the principal analysis and asset scripts from the repository root:

```sh
Rscript scripts/run_revision_phase1.R
Rscript scripts/finalize_phase2_strict.R
Rscript scripts/build_ist_assets.R
Rscript scripts/audit_ist_paper.R
Rscript -e "testthat::test_dir('tests/testthat', reporter='summary')"
```

The first two commands reconstruct Phase 1 and Phase 2 statistical outputs from the frozen local archive. `build_ist_assets.R` computes the matched-120-state cross-occasion contrasts with 10,000 bootstrap resamples, the deferred-cohort telemetry table, all IST vector figures, and the recursive CSV manifest. `audit_ist_paper.R` performs three LaTeX passes, numerical and structured-abstract checks, page rendering, submission ZIP creation, and a fresh-directory compilation of that ZIP.

No LLM API is called by these analysis and audit commands. Re-executing hosted-model calls is separate, requires users' own credentials, and may incur costs. The portable project R used for the frozen analysis was `tools/R/{app}/bin/x64/Rscript.exe`; public users can substitute their restored `Rscript`.

## Archived data and privacy

Raw JSONL checkpoints, local model binaries, installed packages, toolchains, and logs remain outside the public repository. Final CSVs preserve the auditable estimates, intervals, sample sizes, execution windows, and telemetry summaries needed for numerical review. Hosted responses may change after provider updates, so a new call is a new measurement occasion.

`.gitignore` keeps `paper/`, raw checkpoints, local credentials, and toolchain files untracked while allowing final revision CSVs and fixed sensitivity-design files to be shared. No API credentials are included.

## License

Repository materials are licensed under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/), subject to the upstream PokerBench data's own terms. See `LICENSE`.
