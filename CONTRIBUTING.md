# Contributing

Use a small, focused pull request and describe the behavior before and after the
change. Include reproducible steps and relevant validation. The public project
is actively developed; platform support and current limitations are documented
in README.md.

Preserve existing project files, IDs, manual edits, Undo/Redo, Arabic RTL and
English LTR behavior. Preview and export should share geometry and timing.
Add a regression test for a bug fix, and retain existing visual references
unless an intentional output change is independently reviewed.

```sh
flutter pub get
flutter analyze
python3 tool/regression/check.py
flutter test --concurrency=1
```

Native export checks require macOS and local FFmpeg/FFprobe. Account-backed AI
checks are opt-in and can consume account allowance. Never commit credentials,
personal projects, local output folders, failure artifacts or model downloads.
Please use generated or suitably licensed fixtures for reported issues.

Changes to application behavior follow docs/ENGINEERING.md and docs/RELEASING.md. A source
publication does not itself create a signed installer or a new application
version. Contributions retain the repository's AGPL-3.0 license and applicable
upstream notices.
