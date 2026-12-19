# Releasing Nudgely

Releases are published on GitHub under **Releases**, each with a version tag (`v1.2.3`), notes from `CHANGELOG.md`, and the app as a disk image (`.dmg`) and a zip, each with a SHA-256 checksum. The Homebrew cask in `cihatyildiz/homebrew-tap` is updated in the same run.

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
   - builds, signs and notarizes `Nudgely-<version>-apple-silicon.dmg` and `.zip` (with `.sha256` files) with `./scripts/release.sh`,
   - publishes the GitHub Release with that version's changelog section and install steps,
   - updates `Casks/nudgely.rb` in the Homebrew tap.

   If it fails, nothing is published. Fix the problem in a pull request, then delete the tag (`git push origin :refs/tags/v0.2.0`, `git tag -d v0.2.0`) and tag again.

Only the maintainer can create, move or delete `v*` tags (a tag ruleset enforces it).

## Building a zip locally

```bash
./scripts/release.sh                  # build/Nudgely-<version>-apple-silicon.dmg and .zip (+ .sha256)
BUILD_NUMBER=42 ./scripts/release.sh  # with a specific build number
```

Without signing variables the zip is **ad-hoc signed and not notarized**, which is fine for trying a build on your own Mac. To sign and notarize locally, set the same variables the workflow uses (below): `DEVELOPMENT_TEAM` with your Developer ID certificate in your login keychain, plus `NOTARY_KEY_PATH`, `NOTARY_KEY_ID` and `NOTARY_ISSUER_ID`. The script prints which kind of zip it wrote.

## Signing and notarization

Published releases are signed with a **Developer ID Application** certificate and **notarized** by Apple, so they open without any Gatekeeper warning. The Release workflow does this; a release fails rather than publishing an unsigned app (`REQUIRE_NOTARIZATION=1`).

`scripts/release.sh` then checks the signature (Developer ID for the right team, hardened runtime, secure timestamp, no `get-task-allow`), submits the app with `xcrun notarytool`, staples the ticket, and confirms `spctl` reports `source=Notarized Developer ID`. It then builds the disk image, signs it, notarizes and staples it too, so both the `.dmg` and the app inside it open without warnings.

Version 0.1.0 was published before signing was set up and still needs the "Open Anyway" step.

### Signing setup (once, maintainer only)

Everything below happens on the maintainer's Mac and in the repository settings. Nothing secret goes into the repository.

1. **Developer ID Application certificate.** In Xcode: **Settings → Accounts →** your team **→ Manage Certificates… → + → Developer ID Application**. Only the Account Holder can create one. Then in **Keychain Access**, find "Developer ID Application: …", expand it to include the private key, right-click → **Export…**, and save a `.p12` with a strong password.
2. **App Store Connect API key for notarization.** In [App Store Connect](https://appstoreconnect.apple.com/access/integrations/api) → **Users and Access → Integrations → App Store Connect API → Team Keys**, create a key with the **Developer** role. Download the `.p8` (it can only be downloaded once), and note its **Key ID** and the **Issuer ID** at the top of the page.
3. **Team ID:** shown at [developer.apple.com/account](https://developer.apple.com/account) under Membership details.
4. **Add the secrets to the `release` environment** (Settings → Environments → release). The environment only allows `v*` tags, so branches and pull requests can't read them. From a terminal in the repository:

   ```bash
   base64 -i DeveloperID.p12 | gh secret set DEVELOPER_ID_CERT_P12 --env release
   gh secret set DEVELOPER_ID_CERT_PASSWORD --env release   # paste the .p12 password
   gh secret set NOTARY_API_KEY_P8 --env release < AuthKey_XXXXXXXXXX.p8
   gh secret set NOTARY_API_KEY_ID --env release            # the Key ID
   gh secret set NOTARY_API_ISSUER_ID --env release         # the Issuer ID
   gh secret set APPLE_TEAM_ID --env release                # the Team ID
   ```

5. Delete the exported `.p12` and keep the `.p8` somewhere safe (a password manager), or delete it too and create a new key when needed.

The workflow loads the certificate into a temporary keychain and removes it, and the key file, when the job ends.

### When a certificate or key changes

- A Developer ID certificate lasts five years. Apps signed before it expires keep working. Export the new one and update `DEVELOPER_ID_CERT_P12` and `DEVELOPER_ID_CERT_PASSWORD`.
- If a key or certificate leaks, revoke it (App Store Connect for the key, developer.apple.com → Certificates for the certificate), create a new one and update the secrets.

### If notarization fails

The workflow log shows Apple's notarization log. The usual causes are a missing hardened runtime, a missing timestamp or a debug entitlement; `release.sh` checks for each before submitting. To check a downloaded release yourself:

```bash
spctl --assess --type execute --verbose=2 /Applications/Nudgely.app   # source=Notarized Developer ID
xcrun stapler validate /Applications/Nudgely.app
```

## Homebrew

Nudgely is installed with `brew install --cask nudgely` from its own tap, **`cihatyildiz/homebrew-tap`** (a public repository with `Casks/nudgely.rb`). `scripts/homebrew-cask.sh <version> <dmg sha256>` writes the cask; the Release workflow runs it and pushes the result to the tap.

**Setup (once):**

1. Create the public repository `cihatyildiz/homebrew-tap` with a README.
2. Create a [fine-grained personal access token](https://github.com/settings/personal-access-tokens/new) with access to **only** `cihatyildiz/homebrew-tap`, permission **Contents: Read and write**, and an expiry date.
3. Add it to the `release` environment: `gh secret set HOMEBREW_TAP_TOKEN --env release`.

Until the token exists, the workflow publishes the release and skips the cask with a warning. When the token expires, make a new one and update the secret.

**The main Homebrew repository** (`brew install --cask nudgely` without a tap) only accepts apps that are notarized and pass Homebrew's notability check (GitHub stars, forks and watchers). Once Nudgely qualifies, submit the same cask to `Homebrew/homebrew-cask` following [Adding Software to Homebrew](https://docs.brew.sh/Adding-Software-to-Homebrew); its autobump then keeps it current.

To check the cask locally: copy it into a scratch tap (`brew tap-new --no-git you/test`), `brew trust you/test`, then `brew style` and `brew audit --cask --strict` it.
