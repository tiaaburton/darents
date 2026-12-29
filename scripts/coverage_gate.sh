#!/usr/bin/env bash
# 100% coverage gate for Darents.
# Runs the unit test target with coverage and fails if any file listed in
# scripts/covered_files.txt is below 100%. Add files to the manifest as each is
# migrated behind the DataProviding seam / extracted into testable logic.
set -euo pipefail

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
DEST="${DARENTS_SIM:-platform=iOS Simulator,name=iPhone 17}"
DD="build/DerivedData"
MANIFEST="scripts/covered_files.txt"

echo "Running unit tests with coverage…"
xcodebuild test -project DarentsApp.xcodeproj -scheme DarentsApp \
  -destination "$DEST" -derivedDataPath "$DD" \
  -enableCodeCoverage YES -only-testing:DarentsAppTests >/dev/null

XCRESULT="$(find "$DD/Logs/Test" -name '*.xcresult' | sort | tail -1)"
REPORT="$(xcrun xccov view --report "$XCRESULT")"

fail=0
while IFS= read -r file; do
  [ -z "$file" ] && continue
  pct="$(echo "$REPORT" | grep -F "$file" | head -1 | grep -oE '[0-9.]+%' | head -1 | tr -d '%')"
  if [ -z "$pct" ]; then echo "❌ $file — no coverage data"; fail=1
  elif [ "$pct" != "100.00" ]; then echo "❌ $file — ${pct}% (<100%)"; fail=1
  else echo "✅ $file — 100%"; fi
done < "$MANIFEST"

if [ "$fail" -eq 0 ]; then echo "✅ Coverage gate passed."; else echo "❌ Coverage gate FAILED."; exit 1; fi
