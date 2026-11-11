#!/usr/bin/env bash
set -euo pipefail
"tools/R/{app}/bin/x64/Rscript.exe" scripts/run_deepseek_pilot.R "$@"
