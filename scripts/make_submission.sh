#!/usr/bin/env bash
# Collect reviewed files from the checkout into a new submission directory.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
destination=submission
if [[ -e "$destination" || -L "$destination" ]]; then
  echo "Move the existing submission directory before building another one." >&2
  exit 1
fi
mkdir "$destination"
git ls-files -z -- README.md '*.csv' code docs figures outputs tables |
  while IFS= read -r -d '' file; do
    case "$file" in
      archive/*|submission/*|*.npz|outputs/designer_correction/*/chain_*|outputs/designer_correction/data_clean.csv)
        continue ;;
      *.rds)
        if (( $(wc -c < "$file") > 5000000 )); then continue; fi ;;
    esac
    case "$file" in
      README.md|data_clean.csv|dev_subsample.csv|comparison_sample.csv|variable_dictionary.csv|code/*|docs/*|figures/*|tables/*|outputs/*.csv|outputs/*.md|outputs/*.rds)
        mkdir -p "$destination/$(dirname "$file")"
        cp -p "$file" "$destination/$file" ;;
    esac
  done
du -sh "$destination"
