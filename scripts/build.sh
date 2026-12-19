#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

echo "==> Generating Xcode project"
xcodegen generate

echo "==> Building Nudgely (Debug)"
xcodebuild \
  -scheme Nudgely \
  -configuration Debug \
  -destination 'platform=macOS' \
  build
