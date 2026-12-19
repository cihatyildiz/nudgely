## What and why

<!-- What does this change, and which issue does it close? e.g. "Fixes #12" -->

## How I tested it

<!-- Steps you ran, and what you checked by hand. For UI changes, add screenshots in light and dark mode. -->

## Checklist

- [ ] `./scripts/test.sh` passes
- [ ] New logic is in `NudgelyCore` with tests (or explain why not)
- [ ] Bug fixes include a test that fails without the fix
- [ ] Spec (`docs/PRODUCT_SPEC.md`) and user guide (`docs/USER_GUIDE.md`) updated if behaviour changed
- [ ] A line under **Unreleased** in `CHANGELOG.md` if users would notice the change
- [ ] No network access, no new dependencies, no edits to `*.xcodeproj`
- [ ] Controls have accessibility labels (`.axName`), and Reduce Motion / Increase Contrast still work
