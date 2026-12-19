#!/usr/bin/env bash
# Prints the Homebrew cask for a published release.
#
#   ./scripts/homebrew-cask.sh 0.2.0 <sha256 of Nudgely-0.2.0-apple-silicon.dmg>
#
# The Release workflow writes this to Casks/nudgely.rb in the tap repository
# (cihatyildiz/homebrew-tap), so `brew install --cask cihatyildiz/tap/nudgely` installs it.
set -euo pipefail

version="${1:?usage: homebrew-cask.sh <version> <dmg sha256>}"
sha256="${2:?usage: homebrew-cask.sh <version> <dmg sha256>}"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Version must look like 1.2.3, got '$version'" >&2
  exit 1
fi
if [[ ! "$sha256" =~ ^[0-9a-f]{64}$ ]]; then
  echo "sha256 must be 64 lowercase hex characters" >&2
  exit 1
fi

cat <<CASK
cask "nudgely" do
  version "$version"
  sha256 "$sha256"

  url "https://github.com/cihatyildiz/nudgely/releases/download/v#{version}/Nudgely-#{version}-apple-silicon.dmg"
  name "Nudgely"
  desc "Menu bar calendar with meeting alerts and gentle focus tools"
  homepage "https://github.com/cihatyildiz/nudgely"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Nudgely.app"

  uninstall quit: "com.cihatyildiz.nudgely"

  zap trash: "~/Library/Containers/com.cihatyildiz.nudgely"
end
CASK
