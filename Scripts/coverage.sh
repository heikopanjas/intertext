#!/usr/bin/env bash
# Reports line and region coverage for every Intertext Sources/ target.
# The 100% coverage goal (see Docs/intertext_software_design.md phase plan and
# AGENTS.md) is tracked with this script rather than by eyeballing test output.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

# Serialized on purpose: Swift Testing runs tests on parallel threads, and LLVM's coverage
# counters aren't updated atomically. A region whose count is derived by subtracting
# counters can then read as zero after a lost increment, failing the gate at random.
swift test --enable-code-coverage --no-parallel

BIN=$(swift build --show-bin-path)
PROFDATA="$BIN/codecov/default.profdata"

# Swift Build emits one .xctest bundle per test target; the legacy build
# system emits a single IntertextPackageTests bundle. Cover whichever exist.
OBJECTS=()
for BUNDLE in "$BIN"/*.xctest; do
  OBJECTS+=(-object "$BUNDLE/Contents/MacOS/$(basename "$BUNDLE" .xctest)")
done

REPORT=$(xcrun llvm-cov report "${OBJECTS[@]}" \
  -instr-profile="$PROFDATA" \
  -ignore-filename-regex=".build|Tests")
echo "$REPORT"

# Enforce the gate: the TOTAL row must show no missed regions ($3) or lines ($9).
echo "$REPORT" | awk '
  $1 == "TOTAL" { found = 1; if ($3 != 0 || $9 != 0) missed = 1 }
  END {
    if (found == 0 || missed == 1) {
      print "error: line and region coverage must be 100%" > "/dev/stderr"
      exit 1
    }
  }'
