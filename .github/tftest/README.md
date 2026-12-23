# Promote TFTest

Wait for the [TFTest Release workflow](https://github.com/Excoriate/tftest/actions/workflows/release.yaml)
to pass **Verify published Go module and CLI** for the latest stable tag.
Confirm the tag points to the tested commit on main. In this tap, run
**Actions → TFTest formula → Run workflow** on `main`. Enter the tag
including the leading `v`, for example `v0.1.0`.

The read-only job verifies the tag, pins the commit archive and its SHA-256,
and installs and tests the candidate on macOS. A separate job writes only
`Formula/tftest.rb` using this repository's token. No TFTest write access
is needed.

If a run stops, check the formula's current version and commit history before
retrying. The workflow rejects equal versions, rollbacks and unverified
releases. If main advanced, review that change and start a fresh run only
if the promotion is still needed. Don't move a published tag.

After publication, in a clean Homebrew environment:

```bash
brew install excoriate/tap/tftest
tftest version
brew test excoriate/tap/tftest
```

For an existing installation, use `brew update` and
`brew upgrade excoriate/tap/tftest` instead of installing again.
