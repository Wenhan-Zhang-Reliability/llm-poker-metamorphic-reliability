#!/usr/bin/env bash
set -euo pipefail

if [ ! -f DESCRIPTION ]; then
  echo "Run from the project root." >&2
  exit 1
fi

base='https://aihub.caict.ac.cn/datasets/UC-Berkeley/PokerBench/resolve/main'
out='data/raw/pokerbench'
mkdir -p "$out"
files=(
  preflop_1k_test_set_game_scenario_information.csv
  preflop_1k_test_set_prompt_and_label.json
  postflop_10k_test_set_game_scenario_information.csv
  postflop_10k_test_set_prompt_and_label.json
)
for file in "${files[@]}"; do
  curl -fSL --max-time 180 "$base/$file" -o "$out/$file"
done

pointer="$out/postflop_10k_test_set_prompt_and_label.json"
if [ "$(head -n 1 "$pointer")" = 'version https://git-lfs.github.com/spec/v1' ]; then
  payload='{"operation":"download","transfers":["basic"],"objects":[{"oid":"ba4fdbe4dbd0efa1f33b1a5c73fb4e194da3504bcb1a83e68d26392cd27f348c","size":11218970}]}'
  response=$(curl -fsSL --max-time 30 \
    -H 'Accept: application/vnd.git-lfs+json' \
    -H 'Content-Type: application/vnd.git-lfs+json' \
    -d "$payload" \
    'https://aihub.caict.ac.cn/datasets/UC-Berkeley/PokerBench.git/info/lfs/objects/batch')
  url=$(printf '%s' "$response" | sed -n 's/.*"href":"\([^"]*\)".*/\1/p')
  if [ -z "$url" ]; then
    echo "No LFS download URL returned." >&2
    exit 1
  fi
  curl -fSL --max-time 180 "$url" -o "$pointer"
fi

sha256sum "$out"/*
