# Permanent regression protection

A solved bug becomes a compatibility contract, not a one-time check. The source
of this protection is `tool/regression/contracts.json`: each stable ID records
preserved behavior, executable tests, durable fixtures and separate native/manual
gates. The initial catalog covers startup motion/audio, stored projects, narration
loudness, semantic scene sync, incremental timeline planning, and artwork/order.
It is a curated starting set, not an exhaustive inventory of every historical fix.

## Use on every related change

```sh
# Validate all registered test/fixture paths without starting Flutter.
python3 tool/regression/check.py
# Run one affected contract; repeat --contract for intersecting features.
python3 tool/regression/check.py --run --contract startup-motion-audio
# Run every registered focused check, deduplicating shared test files.
python3 tool/regression/check.py --run
# Verify the gate itself rejects missing coverage and failed test runs.
python3 -m unittest discover -s tool/regression -p 'test_*.py'
```

The runner exits unsuccessfully on invalid catalogs, missing tests/fixtures,
unknown IDs or failed Flutter tests. It uses the existing native-export define
and sequential execution policy. It prints native and manual requirements rather
than falsely marking them executed. The Hosted real-audio review and performance-fixture generator retain their
existing opt-in defines and skip by default; their required commands are printed
in the catalog gates. These skips must not be presented as passed real-audio or
performance acceptance.

Test files remain the existing behavioral
source of truth; the catalog does not duplicate test assertions or freeze source
hashes, allowing safe implementation changes.

For a new bug, first create a reproducing regression, then implement the fix and
register/extend the corresponding contract. Preserve other patterns: RTL/LTR,
themes, groups/overlaps, manual timing, audio backups, stale sessions, cancel,
Undo/Redo, save/reopen and intermediate preview/export frames as applicable.
Record actual commands, source identity, results and limits with the change.
Intentional behavior changes need owner agreement and reviewed replacement
coverage, never a silently deleted/skipped/weakened regression.

## Acceptance and automation

`tool/prepare_release.py` validates the catalog and gate tests before its existing
analysis, actual native audio checks, complete sequential Flutter suite and macOS
Release build. Failed checks prevent packaging. This adds no publication action;
publication still follows owner authorization and the release workflow.

The `Permanent regression catalog` GitHub workflow checks catalog integrity and
its Python tests on pull requests or manual dispatch. It **does not run Flutter,
native playback, performance or visual acceptance**. The public quality workflow
also validates metadata and the catalog, selects affected Flutter tests and runs
analysis for runtime changes. See [affected checks](affected-checks.md) for the
dependency graph, conservative complete-gate fallbacks and retained artifacts.
Branch-protection settings are managed separately; require the planning check as
well as applicable execution checks if enabling protection.

Shared engine, storage, localization, export or cross-feature edits select their
transitive test consumers. Unmapped runtime/build inputs and release preparation
retain the complete suite and Release build. Visual/audio
and performance changes additionally require representative native playback,
listening and matched Profile measurements; golden pixels or mock audio alone do
not establish these properties. Preserve failed evidence instead of replacing it
with a passing-only history.

## Limits

This catches registered files disappearing and behavior covered by assertions
failing. It cannot prove that tests have not been subtly weakened, automatically
identify every new bug, prevent an authorized user bypassing local checks, or
promise no future regressions. Code review, maintained fixtures, explicit manual
acceptance and required remote checks complement the automated guard.

## Regression checklist

Record the behavior each fix must preserve, an automated test, and stable fixtures when needed. Run the relevant contracts and affected consumers before accepting a related change. Unqualified impact and release preparation require the complete suite and a release build.

Missing test files or failed checks stop release preparation. Listening, visual review, and performance measurements require separate checks. Keep existing regression assertions intact when implementing a fix.

## Local tooling validation — 2026-10-11

All six focused groups ran successfully: 198 checks passed, with the two existing
opt-in reviews skipped as described above. Seven Python gate tests passed,
including missing-test/fixture rejection, unsafe paths, duplicate/unknown IDs,
failed Flutter propagation and release-step ordering. Flutter analysis, release
metadata and whitespace checks passed. Application source was not edited in this
protection-only task; no new application version, build or publication was made.
Logs and tooling hashes: `artifacts/startup-motion/regression-gate-validation.json`.
