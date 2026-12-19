#!/usr/bin/env bash
# Builds a Release Nudgely.app for Apple silicon and zips it to
# build/Nudgely-<version>-apple-silicon.zip, plus a .sha256 file.
#
#   ./scripts/release.sh                  # build number 1
#   BUILD_NUMBER=42 ./scripts/release.sh  # CI passes its run number here
#
# The zip is ad-hoc signed and not notarized (see docs/RELEASE.md).
set -euo pipefail

cd "$(dirname "$0")/.."

version="$(./scripts/version.sh)"
build_number="${BUILD_NUMBER:-1}"
derived="build/DerivedData"
zip="build/Nudgely-$version-apple-silicon.zip"

echo "==> Generating Xcode project"
xcodegen generate

echo "==> Building Nudgely $version ($build_number), Release, Apple silicon"
rm -rf "$derived"
xcodebuild \
  -scheme Nudgely \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath "$derived" \
  CURRENT_PROJECT_VERSION="$build_number" \
  build

app="$derived/Build/Products/Release/Nudgely.app"
if [[ ! -d "$app" ]]; then
  echo "Release Nudgely.app was not found at $app" >&2
  exit 1
fi

built="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
if [[ "$built" != "$version" ]]; then
  echo "Built app says version $built, expected $version" >&2
  exit 1
fi

archs="$(lipo -archs "$app/Contents/MacOS/Nudgely")"
if [[ "$archs" != "arm64" ]]; then
  echo "Built app contains '$archs'; releases must be Apple silicon (arm64) only" >&2
  exit 1
fi

rm -f "$zip" "$zip.sha256"
ditto -c -k --keepParent "$app" "$zip"
(cd build && shasum -a 256 "$(basename "$zip")" > "$(basename "$zip").sha256")

echo "==> Wrote $zip (arm64 only)"
echo "    $(cat "$zip.sha256")"
