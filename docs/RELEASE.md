# Releasing Nudgely

Releases are published on GitHub under **Releases**, each with a version tag (`v1.2.3`), notes from `CHANGELOG.md`, and the app zip plus its SHA-256 checksum.

## Versions

- The version lives in one place: `MARKETING_VERSION` in `project.yml`. `./scripts/version.sh` prints it.
- Versions follow [Semantic Versioning](https://semver.org/): **MAJOR** for big or breaking changes, **MINOR** for new features, **PATCH** for bug fixes.
- The build number (`CFBundleVersion`) is the GitHub Actions run number of the release build, so it always goes up. Local builds use `1`.
- Every pull request adds a line under **Unreleased** in `CHANGELOG.md`.

## Apple silicon only

Release builds are **arm64 only** (`ARCHS: arm64` in the Release config of `project.yml`), so they run on Apple silicon Macs (M1 or later) and not on Intel Macs. `release.sh` checks the built app with `lipo` and refuses anything else, and the zip name ends in `-apple-silicon`. Debug builds keep the default architectures, so contributors on Intel Macs can still build and test.

## Making a release

1. **Bump the version** on a branch, and open a pull request:

   ```bash
   git checkout -b release/0.2.0 origin/main
   ./scripts/bump-version.sh minor        # or patch, major, or an exact 0.2.0
   xcodegen generate
   git commit -am "chore: release 0.2.0"
   git push -u origin release/0.2.0
   ```

   The script sets `MARKETING_VERSION` and turns **Unreleased** in `CHANGELOG.md` into `## [0.2.0] - <today>`. Tidy the notes in the pull request if needed.

2. **Merge the pull request** once the Tests check passes.

3. **Tag the merge commit** on `main` and push the tag:

   ```bash
   git checkout main && git pull
   git tag -a v0.2.0 -m "Nudgely 0.2.0"
   git push origin v0.2.0
   ```

4. The **Release** workflow (`.github/workflows/release.yml`) then:
   - checks the tag matches `MARKETING_VERSION` and that `CHANGELOG.md` has a section for it,
   - runs `./scripts/test.sh`,
   - builds `Nudgely-<version>-apple-silicon.zip` and its `.sha256` with `./scripts/release.sh`,
   - publishes the GitHub Release with that version's changelog section and install steps.

   If it fails, nothing is published. Fix the problem in a pull request, then delete the tag (`git push origin :refs/tags/v0.2.0`, `git tag -d v0.2.0`) and tag again.

Only the maintainer can create, move or delete `v*` tags (a tag ruleset enforces it).

## Building a zip locally

```bash
./scripts/release.sh                  # build/Nudgely-<version>-apple-silicon.zip (+ .sha256)
BUILD_NUMBER=42 ./scripts/release.sh  # with a specific build number
```

The zip is **ad-hoc signed and not notarized**, so macOS shows an "Open Anyway" step the first time (the release notes and `docs/USER_GUIDE.md` explain it). Removing that step needs a Developer ID, below.

## Developer ID (manual)

1. In `project.yml`, set `DEVELOPMENT_TEAM` to your team id and switch Release `CODE_SIGN_IDENTITY` to `Developer ID Application`.
2. Run `xcodegen generate`, then archive from Xcode (Product → Archive) or:

```bash
xcodebuild \
  -scheme Nudgely \
  -configuration Release \
  -archivePath build/Nudgely.xcarchive \
  archive
```

3. Export a Developer ID app (Xcode Organizer, or `xcodebuild -exportArchive`).
4. Notarize and staple:

```bash
xcrun notarytool submit build/Nudgely-<version>-apple-silicon.zip \
  --apple-id "you@example.com" \
  --team-id "TEAMID" \
  --password "@keychain:AC_PASSWORD" \
  --wait

xcrun stapler staple path/to/Nudgely.app
```

5. Zip the stapled app again and keep that zip. Do not run these commands from the agent unless you have asked for a signed release.
