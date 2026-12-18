#!/bin/zsh
# Runs the core tests, with full Xcode or with only the Command Line Tools (see toolchain.sh).
# Extra arguments go to `swift test`, e.g. ./scripts/test.sh --filter SafetyTests
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/toolchain.sh
swift test --scratch-path .build-tests $TEST_FLAGS "$@"
