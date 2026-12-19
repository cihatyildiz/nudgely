#!/usr/bin/env bash
# Sets the next version and dates its CHANGELOG section.
#
#   ./scripts/bump-version.sh patch    # 0.1.0 -> 0.1.1  (bug fixes)
#   ./scripts/bump-version.sh minor    # 0.1.0 -> 0.2.0  (new features)
#   ./scripts/bump-version.sh major    # 0.1.0 -> 1.0.0  (big or breaking changes)
#   ./scripts/bump-version.sh 0.3.0    # an exact version
#
# It edits MARKETING_VERSION in project.yml and turns "## [Unreleased]" in CHANGELOG.md
# into "## [X.Y.Z] - YYYY-MM-DD", leaving a fresh empty Unreleased section on top.
# Commit the result in a pull request; after it's merged, tag it (see docs/RELEASE.md).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
current="$("$ROOT/scripts/version.sh")"
IFS=. read -r major minor patch <<<"$current"

case "${1:-}" in
  major) next="$((major + 1)).0.0" ;;
  minor) next="$major.$((minor + 1)).0" ;;
  patch) next="$major.$minor.$((patch + 1))" ;;
  [0-9]*.[0-9]*.[0-9]*)
    next="$1"
    if [[ ! "$next" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
      echo "Version must look like 1.2.3" >&2
      exit 1
    fi
    ;;
  *)
    echo "Usage: $0 major|minor|patch|X.Y.Z   (current: $current)" >&2
    exit 1
    ;;
esac

if [[ "$next" == "$current" ]]; then
  echo "Already at $current" >&2
  exit 1
fi

changelog="$ROOT/CHANGELOG.md"
if ! grep -q '^## \[Unreleased\]' "$changelog"; then
  echo "CHANGELOG.md has no '## [Unreleased]' section" >&2
  exit 1
fi

today="$(date +%Y-%m-%d)"

# project.yml: the one MARKETING_VERSION line.
sed -i '' "s/^\( *MARKETING_VERSION: *\)\"\{0,1\}$current\"\{0,1\} *$/\1\"$next\"/" "$ROOT/project.yml"

# CHANGELOG.md: date the Unreleased section and start a new empty one above it.
NEXT="$next" TODAY="$today" perl -0pi -e \
  's/^## \[Unreleased\]\n/## [Unreleased]\n\n## [$ENV{NEXT}] - $ENV{TODAY}\n/m' "$changelog"

if [[ "$("$ROOT/scripts/version.sh")" != "$next" ]]; then
  echo "project.yml was not updated; check MARKETING_VERSION" >&2
  exit 1
fi

echo "Version $current -> $next"
echo "Next: run xcodegen generate, review CHANGELOG.md, then open a pull request."
