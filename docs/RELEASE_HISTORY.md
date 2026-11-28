# About and release history

Open **Help (?) → About MBSketch / What’s New** from the launch screen or editor. Both pages follow the current language/theme; opening or closing them retains the editor and its project. The current release is expanded first, with the recorded historical versions below it. Notes are bundled and available offline.

`assets/releases/history.json` is the canonical catalog. Add a newest-first release with a semantic version, a positive monotonically increasing build number, and substantive `en` and `ar` bullet lists. Historical entries are preserved; dates and build numbers absent from the original record are intentionally not invented.

Run `python3 tool/sync_releases.py` to update `pubspec.yaml` and `CHANGELOG.md`, then `python3 tool/sync_releases.py --check` and `flutter test test/app_info_test.dart`. The normal Flutter suite includes package/catalog consistency and bilingual narrow-layout navigation checks. The engineering guide records this maintenance requirement for future changes. Automated validation catches inconsistent metadata, but meaningful release notes still need to be written with each change.

The release archive is documentation, not an installer manager. To make an actual release recoverable, preserve its installer and tag/retain the source commit when publishing. Do not overwrite historical notes to describe later behavior. Custom `--build-name`/`--build-number` overrides should be avoided: release builds should use the synchronized catalog/package version so the in-app record matches the artifact.
