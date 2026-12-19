#!/usr/bin/env bash
# Builds a Release Nudgely.app for Apple silicon and packages it as
#   build/Nudgely-<version>-apple-silicon.dmg   (drag-to-Applications disk image)
#   build/Nudgely-<version>-apple-silicon.zip
# each with a .sha256 file.
#
#   ./scripts/release.sh                  # build number 1
#   BUILD_NUMBER=42 ./scripts/release.sh  # CI passes its run number here
#
# Signing (see docs/RELEASE.md):
#   - By default the app is ad-hoc signed and not notarized. Anyone can build it this way.
#   - With DEVELOPMENT_TEAM set, it's signed with the "Developer ID Application" certificate
#     for that team, with a secure timestamp and the hardened runtime.
#   - With NOTARY_KEY_PATH, NOTARY_KEY_ID and NOTARY_ISSUER_ID also set (an App Store Connect
#     API key), it's notarized by Apple and the ticket is stapled to the app before zipping.
#   - REQUIRE_NOTARIZATION=1 (set by the release workflow) fails instead of falling back.
set -euo pipefail

cd "$(dirname "$0")/.."

version="$(./scripts/version.sh)"
build_number="${BUILD_NUMBER:-1}"
derived="build/DerivedData"
zip="build/Nudgely-$version-apple-silicon.zip"
dmg="build/Nudgely-$version-apple-silicon.dmg"

team="${DEVELOPMENT_TEAM:-}"
notarize=0
if [[ -n "${NOTARY_KEY_PATH:-}" && -n "${NOTARY_KEY_ID:-}" && -n "${NOTARY_ISSUER_ID:-}" ]]; then
  notarize=1
fi
if [[ "${REQUIRE_NOTARIZATION:-0}" == "1" ]]; then
  if [[ -z "$team" || "$notarize" != "1" ]]; then
    echo "REQUIRE_NOTARIZATION=1 needs DEVELOPMENT_TEAM, NOTARY_KEY_PATH, NOTARY_KEY_ID and NOTARY_ISSUER_ID" >&2
    exit 1
  fi
fi
if [[ "$notarize" == "1" && -z "$team" ]]; then
  echo "Notarizing needs a Developer ID signature: set DEVELOPMENT_TEAM too" >&2
  exit 1
fi

# Submits a file to Apple's notary service and waits. Prints Apple's log and fails if rejected.
notarize_file() {
  local file="$1" result status submission
  result="$(xcrun notarytool submit "$file" \
    --key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID" \
    --wait --timeout 30m --output-format json)"
  status="$(/usr/bin/plutil -extract status raw -o - - <<<"$result" 2>/dev/null || true)"
  submission="$(/usr/bin/plutil -extract id raw -o - - <<<"$result" 2>/dev/null || true)"
  echo "    $(basename "$file"): submission $submission, $status"
  if [[ "$status" != "Accepted" ]]; then
    echo "Notarization was not accepted. Apple's log:" >&2
    if [[ -n "$submission" ]]; then
      xcrun notarytool log "$submission" \
        --key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID" >&2 || true
    fi
    exit 1
  fi
}

signing=()
if [[ -n "$team" ]]; then
  signing=(
    DEVELOPMENT_TEAM="$team"
    CODE_SIGN_IDENTITY="Developer ID Application"
    CODE_SIGN_STYLE=Manual
    OTHER_CODE_SIGN_FLAGS="--timestamp"
    CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
  )
fi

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
  ${signing[@]+"${signing[@]}"} \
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

if [[ -n "$team" ]]; then
  echo "==> Checking the Developer ID signature"
  codesign --verify --strict --deep --verbose=2 "$app"
  details="$(codesign -dvv "$app" 2>&1)"
  if ! grep -q "^Authority=Developer ID Application: .*($team)$" <<<"$details"; then
    echo "The app isn't signed with a Developer ID Application certificate for team $team" >&2
    echo "$details" >&2
    exit 1
  fi
  if ! grep -q "flags=.*(runtime)" <<<"$details"; then
    echo "The app is signed without the hardened runtime, which notarization requires" >&2
    exit 1
  fi
  if ! grep -q "^Timestamp=" <<<"$details"; then
    echo "The signature has no secure timestamp, which notarization requires" >&2
    exit 1
  fi
  if codesign -d --entitlements - --xml "$app" 2>/dev/null | grep -q "get-task-allow"; then
    echo "The app has the get-task-allow entitlement, which notarization rejects" >&2
    exit 1
  fi
fi

if [[ "$notarize" == "1" ]]; then
  echo "==> Notarizing the app (this usually takes a few minutes)"
  upload="build/notarize-upload.zip"
  rm -f "$upload"
  ditto -c -k --keepParent "$app" "$upload"
  notarize_file "$upload"
  rm -f "$upload"

  echo "==> Stapling the notarization ticket"
  xcrun stapler staple "$app"
  xcrun stapler validate "$app"
  assessment="$(spctl --assess --type execute --verbose=2 "$app" 2>&1)"
  echo "    $assessment"
  if ! grep -q "source=Notarized Developer ID" <<<"$assessment"; then
    echo "Gatekeeper doesn't accept the app as notarized" >&2
    exit 1
  fi
fi

rm -f "$zip" "$zip.sha256" "$dmg" "$dmg.sha256"
ditto -c -k --keepParent "$app" "$zip"

echo "==> Making the disk image"
staging="build/dmg-staging"
rm -rf "$staging"
mkdir -p "$staging"
ditto "$app" "$staging/Nudgely.app"
ln -s /Applications "$staging/Applications"
hdiutil create -quiet -volname "Nudgely" -srcfolder "$staging" -fs HFS+ -format UDZO -ov "$dmg"
rm -rf "$staging"
if [[ -n "$team" ]]; then
  # The same Developer ID certificate the app was signed with (by its SHA-1, so it's unambiguous).
  identity="$(security find-identity -v -p codesigning | awk -v t="($team)" '/Developer ID Application/ && index($0, t) { print $2; exit }')"
  if [[ -z "$identity" ]]; then
    echo "No Developer ID Application identity for team $team in the keychain" >&2
    exit 1
  fi
  codesign --sign "$identity" --timestamp "$dmg"
  codesign --verify --verbose=2 "$dmg"
fi
if [[ "$notarize" == "1" ]]; then
  echo "==> Notarizing the disk image"
  notarize_file "$dmg"
  xcrun stapler staple "$dmg"
  xcrun stapler validate "$dmg"
  assessment="$(spctl --assess --type open --context context:primary-signature --verbose=2 "$dmg" 2>&1)"
  echo "    $assessment"
  if ! grep -q "source=Notarized Developer ID" <<<"$assessment"; then
    echo "Gatekeeper doesn't accept the disk image as notarized" >&2
    exit 1
  fi
fi

for file in "$dmg" "$zip"; do
  (cd build && shasum -a 256 "$(basename "$file")" > "$(basename "$file").sha256")
done

if [[ "$notarize" == "1" ]]; then
  signed_as="Developer ID, notarized"
elif [[ -n "$team" ]]; then
  signed_as="Developer ID, not notarized"
else
  signed_as="ad-hoc signed, not notarized"
fi
echo "==> Wrote $dmg and $zip (arm64 only, $signed_as)"
echo "    $(cat "$dmg.sha256")"
echo "    $(cat "$zip.sha256")"
