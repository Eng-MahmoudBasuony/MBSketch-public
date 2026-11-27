## Current session update — 2026-10-07

Owner renewed unattended device availability; temporary caffeinate only is active.
Latest automated-validated production source is `5c654017259a9bc968a3330ecd0dd4b4dcd2f7dd`.
1363 full tests/catalog/analyze/macOS Release passed with651 unchanged input hashes.
The older03b cohort below is historical and must not verify the latest correction.
A new current-source slow/error build is being prepared; a bounded diagnostic ungated
build will investigate the observed user-video stall. No production lifecycle/focus
change is justified by the gray titlebar alone. Compiled chain review must precede
launch. Source preparation alone remains insufficient for native acceptance.

# Reference startup: native QA preparation checklist

This is preparation only, not native validation. Source pin for the next cohort is
`03b3c5422ae6ec38b7fbbc61bcde18e05f07e03d` (bootstrap/classic-palette test fixtures above `ac36273`; production unchanged).
Final source checks are still running separately; their recorded status, rather than this
checklist, determines whether the source is ready for QA builds:
[stage results](../../artifacts/review/reference-startup/final-checks/results.json),
[input hashes](../../artifacts/review/reference-startup/final-checks/inputs-before.json),
[analyze log](../../artifacts/review/reference-startup/final-checks/analyze.log),
[full-suite log](../../artifacts/review/reference-startup/final-checks/full-tests.log).
The separate bootstrap log records **28 PASS**; the final QA preparer proof records
**10 PASS**. Neither proves native animation, capture, persistence or readiness.

## Preparation preconditions

Use a clean managed QA source checkout at the source pin; preserve the main
checkout's unrelated untracked `output/` and all earlier QA directories. Do not
run SDK work until the current source pipeline has explicitly ended and SDK is idle.

The persistent variant audits the resolved Foundation implementation using this
checkout's ignored `.dart_tool/package_config.json`. A clean checkout lacks that
file. Run `flutter pub get` once after SDK is free; verify `pubspec.lock` and all
tracked inputs remain unchanged. The lock pins `shared_preferences_foundation`
2.5.7; its nil-suite options use the private signed app bundle's defaults domain.
Frozen preparer SHA256 is
`1f732d9f727a99323908505d537b535958ae21ec95d17e6f3b9ad993bfcb8794`;
test input SHA256 is
`1eab32306c25b5fa7964ba838453812d48ab12aea68242848a7bc32508517d3f`.
The preparer audits Dart/Swift implementation hashes, then compares them with the
isolated build's resolved hashes. Preserve any failed partial output; create a
new output path, never reuse/overwrite it. Do not copy an unexplained stale resolver.

## Exact sequential build commands

After source-check acceptance and exclusive SDK availability, run from the clean
managed checkout. These commands prepare/build only; none launch or activate:

```sh
python3 tool/qa/prepare_startup.py --output /Users/example/.codex/qa/reference-startup-03b3c54-20261007/slow-ar-built --language ar --theme dark --palette reference --reference-content-size --build
python3 tool/qa/prepare_startup.py --output /Users/example/.codex/qa/reference-startup-03b3c54-20261007/persistent-fast-en-built --language en --theme dark --palette reference --persistent-preferences --no-stage-gate --reference-content-size --build
python3 tool/qa/prepare_startup.py --output /Users/example/.codex/qa/reference-startup-03b3c54-20261007/reduced-muted-ar-built --language ar --theme dark --palette reference --reduce-motion --mute --reference-content-size --build
```

Stop a failed preparation/build and retain its output separately. Subsequent
preparation requires an explicit inspected recovery; no automatic retry. The
three builds run sequentially, without simultaneous SDK/measurement work.

## Compiled preparation review before requesting the device

- Manifest source commit, archive, tool/helper, production-input and generated-input
  hashes must match the frozen inputs. Invert all allowed editor/native patches
  exactly; unexpected mutations invalidate the artifact.
- Confirm the native content-size adapter is present in the compiled host and the
  generated main uses the intended preference/backend/gate flags. Exact reference
  sizing is QA-only; `nativeHostUnchangedExceptIdentity` must be false for these builds.
- Preserve the raw compiled app/inventory before signing its separate Launch copy.
  Compare executable/AOT/assets and unchanged nested signatures; review strict deep
  verification plus the intended Release entitlements and exact private BID.
- Each variant uses a unique private container and identity-bound nonce/source/PID/
  attempt protocol. No focus/activation/restoration is injected by the content-size
  route; requested sizing alone proves nothing.
- Actual first-framework-post-frame and gated viewport observations must agree on
  native content bounds/backing scale, Flutter physical `1672×941`/DPR and private
  PID/BID. Callback completion is not proof of raster completion or app readiness.
  Inspect an actual painted screenshot; crop the verified content only, never resize.
  A size/identity mismatch invalidates reference comparison.
- Persistent fast QA must retain the actual native backend. On the same signed
  bundle's new-PID relaunch, require `seededThisLaunch=false`, actual UI choices
  read before runApp, and private defaults evidence. A fresh bundle or InMemory
  run cannot prove persistence. First-frame entry is explicitly not application-ready.
- Obtain reviewer acceptance of the entire compiled preparation chain before launch.
  Runtime visual/audio/error/retry/close and save/relaunch gates remain pending.

Device session remains **20–25 minutes after preparation**, subject to renewed
owner availability. Do not launch windows, capture audio/video, activate or prevent
sleep during this preparation. Keep rejected ZIP artifacts excluded.
