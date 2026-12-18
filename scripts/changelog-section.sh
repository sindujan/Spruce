#!/bin/zsh
# Prints one version's section of CHANGELOG.md (without its heading), e.g. ./scripts/changelog-section.sh 1.1.0
# Used for the GitHub release notes and for the "What's new" text in the update window.
set -euo pipefail
cd "$(dirname "$0")/.."
V="${1:?usage: changelog-section.sh <version>}"
awk -v v="$V" '
  $0 ~ "^## \\[" v "\\]" { on = 1; next }
  on && /^## \[/ { exit }
  on && /^\[[^]]+\]: / { exit }
  on { print }
' CHANGELOG.md | sed -e '/./,$!d' | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}'
