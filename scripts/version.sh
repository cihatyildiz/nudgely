#!/usr/bin/env bash
# Prints the app version (MARKETING_VERSION in project.yml), the single source of truth.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
version="$(sed -n 's/^ *MARKETING_VERSION: *"\{0,1\}\([0-9][0-9.]*\)"\{0,1\} *$/\1/p' "$ROOT/project.yml" | head -n 1)"

if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Could not read MARKETING_VERSION (MAJOR.MINOR.PATCH) from project.yml" >&2
  exit 1
fi
echo "$version"
