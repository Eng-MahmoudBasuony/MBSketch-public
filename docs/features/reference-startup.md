# Reference startup and appearance

Status: implemented candidate; native verification and publication remain blocked.
Baseline: `a2b7783f6f81045e265921fe177a066f87da8645` (published 0.8.118 application
source is `c24240d`). Candidate branch: `feature/reference-startup-theme`.
The owner's previous native-QA publication waiver applied to0.8.118 only.

## Current unattended validation — 2026-10-07

Production candidate `038f8e3` adds only an opaque theme background outside the
existing ready-transition opacity, plus its regression coverage and bilingual
release note. Four palette/brightness first-frame pixel cases fail on `2d69e6d`
with transparent RGBA, and all69 focused checks pass after the correction. The
mounted input/focus/selection contract is preserved. This independently proves
an alpha problem; it does not establish the cause of the black samples in the
Debug recording. Fresh catalog/analyze/macOSRelease checks pass, with1368 native-export-enabled sequential tests and652 unchanged input hashes ([proof](evidence/reference-startup/ready-transition-final-source-checks.json)). Current-source native delivery and canonical packaging remain gates.

The preserved session is `artifacts/review/reference-startup/session-20261007-0825`.
On the preceding production-equivalent `2d69e6d`/`5c65401`, actual slow Arabic
failure/Retry and close were exercised. Same signed private bundle relaunch in
PID96496 restored Arabic/light/classic/muted preferences before runApp, with
`seededThisLaunch=false`; accidentally copied prior-process records are excluded.
Matched English/dark/reference runs PID96646 Release and PID96679 Debug show
progressive native pencil/stroke positions through the full endpoint at20fps.
Observer-to-ready was1.436s and1.839s respectively, not a cold-start benchmark.
Native active=true/key=false is retained. These isolated empty-preference runs
neither reproduce nor explain the unidentified Android Studio user video freeze.

Existing native videos include actual system AAC. A guarded, normalized waveform
correlation identifies the unchanged approved pencil and basmala recordings in
both captures; raw data and the initial invalid zero-energy numeric attempt are
preserved in `artifacts/review/reference-startup/audio-correlation-20261007`.
This is objective recorded-signal evidence, not a claim of subjective listening,
perfect synchronization or universal smoothness. Reviewer interpretation is separate.

The earlier1672×942 capture remains excluded from the strict reference gate.
A fresh current-source public-child capture now proves1672×941 atDPR2 in both
native and Dart first-frame records (PID7121). Exact screen-geometry crop, source/
bundle/nonce and hashes were independently reconstructed; endpoint alignment is
accepted within stated matte/ICC/rounded-corner limits, not pixel-identical.
Ordinary responsive/keyboard/motion QA uses its unchanged native host.
[Current native evidence](evidence/reference-startup/current-native-20261007.json)
keeps this fixed-child image check separate from ordinary-host checks.

A read-only aggregate of the original preferences identifies about299MiB serialized
recent projects and73MiB recovery data, versus the empty private QA stores. The
current recent path synchronously decodes/re-encodes projects on the UI isolate.
This is a concrete workload difference and a diagnostic hypothesis, not a proved
cause of the supplied freeze. Original preference contents/projects were not
modified or copied into QA. No optimization, leak or speed improvement is claimed.

## Source and responsibilities

The approved1672×941 RGB reference has SHA256
`3b44be9afb66aaa7149718049827e184c5d966406fdba905db269a8b4daf3249`.
It is a test fixture, not a runtime background. `tool/qa/extract_startup_reference.py`
reproducibly extracts separate logo, pencil, stroke, Arabic caption and reconstructed
paper assets. `assets/startup/reference-manifest.json` records bounds, hashes,
reference-viewBox geometry and alpha limits. The original branding assets and
approved sounds are unchanged.

`StartupArtworkAssets` owns exactly five decoded images (about7.01MiB of raw
RGBA pixels, not measured process/GPU memory). Codecs are disposed, successful
images survive Retry, failed images retry explicitly, and late decodes are disposed
after close. The editor releases these images after the outgoing painter is
unmounted; no project cache, document history or renderer shares ownership.

`StartupCubit` retains phase readiness/checkpoints and the established recovery,
library, demo-plan and failure policy. `StartupIntroCubit` borrows preparation and
optional audio, owns immutable sequence state and subscriptions, and accepts the
sole presentation clock's progress. `StartupIllustration` owns one1400ms candidate
AnimationController. The pencil is anchored at its graphite tip, transformed by
path tangent; the textured stroke is revealed by that same path/progress. Final
pixels use the complete stroke asset, not a newly drawn substitute.

The new user instruction intentionally supersedes the preceding unlimited-motion/
immediate-destination policy: one short cycle completes before transitioning when
preparation is fast. Slow preparation holds the final composition without replay.
Errors stop motion and expose translated Retry; Reduce Motion is static. A once-only
mounted destination post-frame acknowledgement gates basmala, after pencil stop.
Optional audio never gates readiness. Closing/muting invalidates late work;
separate opening players are owned/disposed at editor composition. Project audio,
clock, timing, preview/export and Undo/Redo are not changed.

The pinned audio library installs a frame-position updater by default. Opening
players have no position consumers, so their default factory explicitly disables
that supported optional updater; custom factories remain unchanged. Two actual-player
regressions failed with one callback before the correction and pass with zero
callbacks/position polls and disposed transport owners afterward. The22 focused
checks and source hashes are [preserved](evidence/startup-intro-position-updater-20261007.json).
This is a Flutter/mock-transport lifecycle result, not evidence of a native leak
or a measured memory reduction.

## Appearance and localization

The unobstructed reference background's sampled modal RGB is(27,27,27), `#1b1b1b`;
see [sampling](evidence/reference-startup/palette-sampling.json). ReferenceThemeTokens
owns sampled identity colors and named derived surface/border/interaction colors.
Light mode derives legible colors from the new palette; dark mode uses the sampled
base. The main editor surround also uses this palette surface; Classic retains
its original named `#808080` workspace surround. A loaded real-consumer test
failed on the old surround in both modes, then17 related checks passed. It
proves identical project/plan/history/resource identities and representative
intermediate/final shared-renderer preview and non-preview-path pixels across
palette switches; this is not a native encoder/file check;
see [evidence](evidence/reference-startup/board-surround-regression-20261007.json).
The previous exact ThemeData remains the Classic palette. Palette and
Light/Dark/System are independent. The startup paper retains the approved charcoal
artwork rather than applying paper texture to application controls.

`AppearanceCubit` owns the immutable choice; `PreferencesAppearanceStore` persists
one atomic snapshot. Actual main restores choice and opening sound before the first
Flutter frame and independently predecodes startup artwork. The previous code had
no persisted theme mode or startup mute key; no hypothetical legacy preference is
migrated. Missing keys use System/reference and enabled sound; sound read failure
keeps this launch muted, without writing over a possibly unreadable mute choice.
Write failure keeps the session choice and reports a localized warning.

Normal Arabic at readable reference scale uses the separately extracted original
caption with localized live-region Semantics and excluded duplicate image semantics.
English, failures, narrow windows and accessibility scaling use live translated text.
The scaling guard uses the actual caption font size, including nonlinear scaling.
Document/canvas colors, fonts, saved projects and exported artwork are independent.

## Evidence and limits

[Side by side](evidence/reference-startup/side-by-side.webp),
[overlay](evidence/reference-startup/overlay.webp),
[8× difference](evidence/reference-startup/diff-x8.webp),
[metrics](evidence/reference-startup/comparison.json), and
[start](evidence/reference-startup/flutter-motion-0.0.webp),
[midpoint](evidence/reference-startup/flutter-motion-0.5.webp),
[end](evidence/reference-startup/flutter-motion-1.0.webp) are **headless Flutter**
evidence at1672×941 DPR1. Lossless WebP copies were pixel-compared with captured PNGs.
The normal Arabic caption mean absolute RGB region residual fell from about18 to
about1.5 after extracting its actual glyphs. These region statistics do not prove
native animation quality or100% matching.

The reference is flattened RGB: original alpha and paper hidden behind objects are
not recoverable. Edge/shadow mattes and hidden paper reconstruction are estimates;
scaling/resampling produces additional residuals. Reviewer-discovered stationary
pencil/ shadow artifacts were removed, with positive pixel regressions and new
intermediate captures. Prior failed goldens/diagnostic logs remain preserved under
`artifacts/review/reference-startup`; the eight preceding startup goldens are
intentionally updated for this explicitly requested design. No existing gameplay,
project mutation, recovery deadline or behavior assertion is removed.

Real consumer fixtures now advance virtual time while waiting for the new finite
cycle. Recovery tests still anchor their exact two-second policy at **preparation**
readiness; its timer/history/close assertions are unchanged. This distinguishes
preparation readiness from presentation readiness without adding production QA flags. The
28 focused bootstrap cases passed in the preserved
[focused log](../../artifacts/review/reference-startup/final-checks/bootstrap-focused.log).
The final integrated source `03b3c542` passed clean analysis,1359 tests and macOS
Release, with651 unchanged input hashes ([proof](evidence/reference-startup/final-source-checks.json)). The pipeline is independently
tracked in [results](../../artifacts/review/reference-startup/final-checks/results.json);
Native QA and canonical release packaging remain separate gates.
The two legacy text/SVG fixtures explicitly retain Classic and their ten unchanged
goldens passed exactly;11 consumer checks passed ([proof](evidence/reference-startup/legacy-consumer-palette-proof.json)).

Independent source review: [initial and correction addenda](../refactoring/reviews/reference-startup-initial-20261007.md).
Source/headless checks and compiled QA preparation do **not** replace the remaining
actual native checks. No measured startup-speed or RAM improvement is claimed.

## Remaining acceptance gates

- Fresh isolated macOS Release QA: actual first paint, resize, both languages,
  reference/classic and Light/Dark/System, Reduce Motion and mute, quick/slow/failure/
  Retry/close, once-only transition. Watch start/mid/end tip contact and tune the
  candidate speed only from evidence. Capture native content and a short video
  **with actual sound**; do not dub a synthetic audio timeline and call it native.
- Disk persistence/relaunch in a private QA preference domain: `prepare_startup.py
  --persistent-preferences` retains the actual Foundation backend in a unique
  signed QA bundle domain, seeds only once, and reads choices before runApp.
  Relaunch the same bundle in a new process; a newly prepared bundle does not
  prove restoration. `--no-stage-gate` exercises actual startup without the
  deliberate slow/error inspection wait. Ten final preparer checks passed, but
  generated compilation and native launch/relaunch remain gates. InMemory
  QA seed alone does not prove cross-process persistence. `--reference-content-size`
  configures only the QA native content size from its actual backing scale. A
  status-only channel and once framework-post-frame record verify native bounds,
  Flutter physical size/DPR and private PID/bundle identity. No focus request or
  resize reassertion is used; mismatched content invalidates the comparison,
  without rescaling. Ten final preparer tests passed ([proof](evidence/reference-startup/qa-preparer-final-proof.json));
  callback completion is not proof of raster completion. The actual screenshot
  remains separate visual evidence.
- Native video/audio: the installed `screencapture -h` advertises `-v -V` bounded
  video, `-R` region, and `-A` actual system audio. During the authorized session,
  verify permission and the recorded audio stream, capture only the QA content
  region, and preserve raw recording plus any trimmed excerpt. Help text proves
  capability syntax only, not working capture. No recorder has been launched.
- Native qualitative audio sequence/listening if system-audio capture is unavailable;
  any user participation needed must be requested precisely. No microphone or
  system permission/settings change is authorized merely to capture sound.
- Final clean-source preparation/full checks, macOS Release package/signature review,
  native independent acceptance, then the authorized publication workflow. Other
  platforms/devices and resource-limited/long sessions remain unverified.

Estimated fresh device session:20–25minutes after all builds/tools are prepared.
Do not launch QA, reserve foreground or prevent sleep until renewed owner availability.
The rejected ZIP worker remains excluded. The second queued task has not been supplied;
this feature does not infer its scope.

Native preparation preconditions, exact three-variant commands and compiled
readiness checks are recorded in the [QA preparation checklist](reference-startup-qa-preparation.md).

## Complete-stroke correction — 2026-10-07

The user requires the full line before leaving and drawing sound only while the
pencil moves. Two positive regressions failed on the prior candidate: progress1
could transition synchronously and its completion callback ran before final paint.
Progress1 now stops drawing audio without implying presentation completion. The
view acknowledges completion after the complete composition's framework frame,
once and only while mounted; the destination builds afterward. Reduced motion
starts at its final composition on the first frame. This is submission evidence,
not a claim of physical raster completion or zero native lag.

The final easeInOutSine segment starting at progress0.98 leaves about126ms of
motion for the existing80ms fade. Skipped/late frames still issue zero volume at
the endpoint outside the pending audio queue; epoch guards prevent an earlier
fade/load from restoring audible drawing. Native plugin/audio latency and smoothness
remain to be observed; basmala remains separate, after the actual ready transition.

[Focused proof](evidence/reference-startup/final-stroke-proof.json) records56 passed
checks and unchanged visual goldens. The preceding1359/full/Release result and
three QA builds apply to the preceding source only. Fresh full/Release and rebuilt
QA are required for this correction, followed by the remaining actual session.

## User-video review and fresh automated checks — 2026-10-07

The [fresh source checks](evidence/reference-startup/final-stroke-source-checks.json)
validate `5c654017`:1363 full native-export-enabled tests, analysis, catalog and
macOS Release passed;651 input fingerprints stayed unchanged. This supersedes the
previous pending automated gate only. No repeated suite is required without new inputs.

The [user recording review](evidence/reference-startup/user-video-review.json) records
a visible initial-pose stall followed by an endpoint jump. The user confirms recording
from Android Studio/Flutter; its exact source and build mode are not established.
The gray-to-colored titlebar change is correlated, not a proven cause. Pinned Flutter
enables frames for inactive as well as resumed states. Audio-stream presence is not
qualitative listening evidence. Complete-frame acknowledgement fixes alone do not
resolve this observed continuity failure.

Current native acceptance remains blocked. An opt-in, bounded QA trace will correlate
intro progress, lifecycle/native window events and frame timing with actual recording;
no forced frames, repeated activation or speculative production lifecycle change.
The owner renewed unattended device access; only temporary `caffeinate -di` prevents
sleep and will be stopped when this session finishes. Original projects/settings stay
untouched; rejected ZIP evidence remains separate with no repeated measurements.


### Native continuation and pressure signal — 2026-10-07

Current-source same-bundle persistence is independently accepted: settings process
PID9013 saved Arabic/light/classic/muted; newPID9113 restored those exact choices
before runApp with seededThisLaunch=false. Original preferences were not modified.
Ordinary-host resize preserved the visible error/launcher at the recorded sizes.
Close-during-gate PID8960 exited; its missing asynchronous trace is retained as an
evidence gap rather than a full resource-cleanup pass.

The passive native keyboard observer first proved process-only delivery in PID13033
(no key/main window, nil responder). A new process PID13639 selected its window once
through the actual Window menu **before** testing. Eight native records then target
window2185 and FlutterView; Tab+Space and Tab+Enter each triggered a new Retry,
followed by the launcher. Independent review accepts this bounded keyboard gate,
without claiming a physical human check, focus continuity or a launch-focus cause.
No automatic focus restoration or production keyboard change was introduced.

A private recent-only hypothesis pair uses the same compiled source/artifact and
new processes after excluded native seeds: empty13298 and heavy13519. The validated
309112768-byte fixture contains seven projects and466 graphics with real valid PNG,
SVG and embedded fonts. Recent-stage duration is0.041ms empty versus2868.267ms heavy;
heavy intro progress stays near.03 before jumping to1 at stage completion. This
reproduces a synthetic-pressure stall, not the cause of the unidentified user MOV.
Native preference reading versus synchronous UI-isolate decoding is unresolved.
Separate markers and current-source Profile qualification are required before an
optimization; no isolate/cache/deferred-load change or performance gain is claimed.

The [current native evidence](evidence/reference-startup/current-native-20261007.json)
preserves hashes and failed attempts separately. Full1368/analyze/Release proof
continues to apply to unchanged production038f8e3. Canonical packaging and final
feature acceptance remain blocked by the outstanding pressure investigation.


Prior attempt3 instrumentation follow-up (superseded only for calibration by
the attempt4 result below) separates preparation from runtime acceptance.
The heavy20fps inspection shows partialstroke through nominal13.60s then fullstroke
at13.65s; video timestamps are not mapped to Dart clocks. Neither recent-only
video contains audio, so the pressure-case sound remains unverified. A current
Profile calibration preserved a strict timestamp failure; installed engine source
shows those values represent different frame fields. Reviewer approved a QA-only
exactframeNumber correction, pending fresh compile/native proof. No production
optimization or benchmark acceptance follows this preparation. See the
[diagnostic/qualification record](evidence/reference-startup/recent-pressure-qualification-20261007.json).


Current QA-only exact-frame correction now has native evidence: frame191 is matched
to its actual raster-finish record with matching ready context. This is calibration
only: GUI/VM were not exercised within that120s capture. Independently, reused
control PID27511 showed its New Project dialog and Cancel returned the launcher;
normal owned quit was observed. Neither qualifies a cold comparison, native backend
identity or full cleanup. Raw attempts and limits are preserved separately.
Independent review and excluded native seed design precede any heavy comparison.
Three pencil-silencing PlatformExceptions are also recorded for a focused lifetime
characterization; a race is not established and no production fix is claimed.

Independent reviewer accepted exact-frame calibration and the separate control
functional endpoint within the limits above. The target raw timing entry is outside
the eight-record logging cap; its match uses the reviewed exact-emission path and
summary. QA-only excluded native seed design is approved for implementation, not
its runtime or performance result. The production candidate remains unchanged.


### Opening audio lifetime candidate — 2026-10-07

A minimal reviewed ownership correction drains one bounded pending zero-volume
request before native disposal, retires the published player, and retains retry
ownership after disposal failure. Five positive lifetime cases expose three
failures on the unchanged reference without hanging; all29 affected tests pass
afterward. Root lib/test/tool analysis is clean. Default root analysis separately
found21 errors in retained ignored QA source, not application source; this failure
is preserved and clean-checkout default analysis remains required.

Historical checkpoint status at initial integration: **implemented, verification pending**.
No sound policy/asset, rendering, project or export change; historical native
warning ordering is not proven. Clean source checks/build and the ordinary native
audio/endpoint/close case were pending at that checkpoint and are now recorded
below. Full-suite, startup-pressure and final-package gates remain open.


### Audio candidate current bounded result — 2026-10-07

Candidate8b1eca1 now passes default analysis, catalog and macOSRelease from a
clean checkout, with4659 tracked inputs unchanged. Full sequential suite remains
pending on this source (the old1368 is preceding-source evidence). Exact signed
ordinary-host QA PID36209 exited normally with no captured audio warnings. Actual
AAC/video waveforms and20fps sampled pen progression support the approved pencil
then basmala sequence; independent review accepts this bounded case, without
subjective hearing, exact synchronization, historical-cause or pressure-audio claims.

[Source/native record](evidence/reference-startup/audio-lifetime-candidate-20261007.json)
preserves preparation versus actual result. Startup pressure qualification remains
blocked: attempt5 seeder was denied access to its external fixture by sandbox, before
write. Its failed source/domain/output are preserved; no observed launch or retry.
Reviewer approved fresh attempt6 with the exact fixture bundled **only in seeders**,
no entitlement/system change and no extra asset in observed apps. Actual seed and
read/decode phase proof remain pending. No candidate promotion/publication.
