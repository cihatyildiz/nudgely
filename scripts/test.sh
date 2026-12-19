#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

echo "==> Testing NudgelyCore"
swift test --package-path "$ROOT/Packages/NudgelyCore"

echo "==> Testing Nudgely"
xcodegen generate
xcodebuild \
  -scheme Nudgely \
  -destination 'platform=macOS' \
  test
