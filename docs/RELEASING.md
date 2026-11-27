# Release workflow

## Branches and history

Use English branch names: `feature/<short-name>` for features and `fix/<short-name>` for fixes. Start ordinary work from `develop`, integrate reviewed changes there, and promote validated source to `main`. Keep `main` as the default branch. Use pull requests for future changes so the diff and validation remain reviewable. A solo maintainer can merge after the checks pass.

Stable versions are annotated tags such as `v0.8.28`, paired with GitHub Releases. Do not duplicate source under numbered folders, create a new stable branch for each version, rewrite published tags, force-push shared branches, or delete historical branches during routine publication. A maintenance branch such as `release/0.8` is only needed when supporting an older version alongside newer development.

Existing historical branches remain available. Do not assign historical version tags until the version and exact source commit have been verified.

## Prepare a stable release

1. Update `assets/releases/history.json` for user-visible changes, keeping English and Arabic notes and unique increasing version/build numbers. Run `python3 tool/sync_releases.py` and commit the intended code, assets, and required reference fixtures.
2. From the clean candidate checkout, run `python3 tool/prepare_release.py`. It checks release metadata and the permanent regression catalog/gate tests, analyzes Flutter code, runs actual macOS audio source-switching validation (rejecting duplicate platform-channel replies), runs the complete sequential test suite with native export tests enabled and requires its final complete passing report (an interrupted Flutter process may exit zero), builds macOS Release, finalizes the outer seal when the build uses ad-hoc signing while preserving separately signed sandbox helpers, verifies the complete bundle with strict/deep code-sign checks, and packages the app without modifying source. A configured named signing identity is never downgraded to ad-hoc signing.
3. Review the validation and any relevant manual preview/export checks. Automated success does not establish exact visual parity with another application.
4. Promote that exact commit to `main` without rewriting history. Update `develop` without dropping any integration work. If either branch has diverged, merge and revalidate the resulting candidate.
5. Create an annotated tag matching the catalog version, for example `git tag -a v0.8.28 -m "MBSketch 0.8.28"`. Never move a published tag. Push the stable/integration refs and the tag, preferably with `git push --atomic`.
6. Create a draft GitHub Release for the tag. Attach the ZIP, `RELEASE.json` and `SHA256SUMS` from `artifacts/releases/<version>/`, verify upload state and checksums, then publish. Include the catalog notes and accurately describe the build architecture, signing/notarization status, validation and known limitations.
7. Confirm the remote tag resolves to the validated commit and the published release contains all expected assets. Finish ordinary work on `develop`.

Generated installers stay in the ignored `artifacts/releases/` directory locally and in GitHub Release assets remotely. GitHub also supplies the tagged source archive. A tag records source; it does not preserve a separately built installer by itself.

## Future requests

The owner authorizes this process after each completed code or user-visible change. Publish only after all required validation passes; do not publish each intermediate edit or unfinished work. Include the actual Africa/Cairo publication date in the release title (for example `MBSketch 0.8.29 - 2026-09-18`) and retain a semantic version tag. Documentation-only housekeeping does not require another app version. This does not authorize unattended scheduled work. Keep all new branch names, commit subjects, PR text and release titles in English and omit assistant/tool branding. Product release notes remain bilingual. Preserve existing project files, user assets and saved hand IDs.
