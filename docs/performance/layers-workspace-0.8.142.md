# Layers workspace 0.8.142+207 — local validation

Validation date: 2026-10-12, Africa/Cairo. MacBook Pro M4 Pro, native macOS
Profile with Impeller/Metal, separate QA bundle and independent full project copy.
No production project/preferences/assets were replaced. No Git push or release.

## Acceptance evidence

- Full suite: **1701 passed, 3 existing opt-in skips, zero failures**, 10:56.
  Command: `flutter test --no-pub --dart-define=NATIVE_EXPORT_TEST=true --concurrency=4`.
  The opt-in Hosted loudness listening review, synchronization performance fixture
  and synchronization native review were not enabled. This layer task does not
  establish new listening acceptance for earlier audio features.
- Permanent gate: `python3 tool/regression/check.py --run --contract layers-workspace`:
  **206 passed**, 14:01. Structural catalog checks also passed.
- `flutter analyze`: no issues. `git diff --check`: clean.
- Final source macOS Release build: **190.6 MB**, successful.
- Bilingual release history, package version and CHANGELOG synchronized;
  `python3 tool/sync_releases.py --check` passed.
- The final adaptive 720-file validation manifest matches the tested/built source. Detailed
  results and logs are under ignored `artifacts/layers-workspace/VALIDATION.json`.

The first comprehensive run failed because existing UI tests located expanded
row controls and unscoped checkboxes, and whole-app goldens contained the old
sidebar. It also found an actual Arabic text-scale overflow. Business assertions
were retained while locating controls through the new inspector and TimelinePanel;
all nine changed text/SVG golden images have **zero pixel difference outside the
layer region**. The accessibility overflow was fixed with text-scaled rows/header
space. A resize capture found inspector navigation lost across dock/drawer changes;
one EditorWindow-owned panel Cubit now preserves it. A shorter 300×430 sidebar
left only 35 px of list space with the fixed inspector default. The default now
uses at most half the available body height (capped at 260 px); four Arabic/English
and light/dark regression cases preserve at least 96 px for the list. User-resized
splits retain their established bounds. Failed logs/images were kept. A parallel
Release build invalidated a native-assets path before one suite attempt started;
the subsequent complete suite ran after the build finished and passed.

## Native interface checks

Actual Hosted artwork, single inspector, multi-selection and move dialog were
captured through the native shared renderer, rather than generated mockups.
Mouse/accessibility actions applied a three-element reference move and one Undo
restored the order. Checkboxes selected two elements; adding 0.5 seconds changed
those two delays only, and one Undo restored both delays and project duration.
A native pointer drag also moved three noncontiguous layers as a stable block;
one Undo restored the original positions and project duration. No save was made
to the original. Touch and mouse block dragging, group/range
selection, invalid/stale drafts, responsive navigation, manual timing pins,
Undo/Redo and serialization have durable automated coverage.

## Matched frame comparison

The original protocol was retained: load actual Hosted or ten detailed copies
(20/200 graphics), warm for 2 seconds, 30 selections with canvas-to-list reveal
spaced 100 ms, 12 reorders spaced 120 ms, then drain 400 ms. No analysis, test suite
or builds ran concurrently. Three fresh current app runs repeated the original
20/200 protocol without VM heap queries. Baseline is one pre-change run, so this is
bounded evidence, not a statistical guarantee for every device/input.

Build/raster are separate FrameTiming components; they are not end-to-end input
latency. Threshold is 16.667 ms for each component at 60 Hz. Times below are ms.

| Graphics | Baseline build P95 | Current build P95 range | Baseline raster P95 | Current raster P95 range | Baseline over budget build/raster | Current over budget build/raster |
|---|---:|---:|---:|---:|---:|---:|
| 20 | 7.173 | 6.443–6.758 | 4.601 | 4.213–4.276 | 0/0 | 0/0 of 1417 |
| 200 | 7.615 | 7.205–7.774 | 3.989 | 3.762–3.827 | 2/0 | 1/0 of 1407 |

The one current build-tail frame reached 16.819 ms; baseline large-scene maximum
was 41.363 ms. The first current 200-element P95 was 7.774 ms versus 7.615 ms
baseline, about 2% slower; the other two samples were faster. Do not claim universal zero jank or uniformly
faster performance from these samples.

## Batch operations and repeated memory

A separate final-source phase executed 24 operations per scene: select three
layers, alternate a selected-block row move and an explicit additive timing edit,
spacing 120 ms. It does not measure an OS drag gesture, async plan completion or
end-to-end input-to-display delay, and there is no pre-feature batch baseline.

- 20 graphics: build/raster P95 5.880/4.885 ms; synchronous command P95 0.049 ms, max 0.055 ms; 0/0 over-budget frames out of 180.
- 200 graphics: build/raster P95 5.722/4.207 ms; synchronous command P95 0.116 ms, max 0.132 ms; 0/0 over-budget frames out of 170.

Memory is deliberately reported separately from smoothness. Original RSS after
20/200 was 1.750/2.125 GB. Current fresh matched runs were 2.291–2.346 GB (20) and
1.359–2.540 GB (200). The highest samples are about 34% (20) and 20% (200) above
the single baseline; this cannot be hidden or claimed as memory-neutral. Earlier
pre-adaptive runs also showed a 2.773 GB large-scene tail (30% above baseline);
those logs and their validation JSON are retained, not replaced as failed data. No matched baseline
Dart heap was captured, and native/GPU pools, GC timing and large project import
make RSS noisy. Attribution of that variance remains a validation limit. RSS is resident process
memory, not Dart retained object size; native/GPU pools, GC and OS reclamation may contribute
to the 20/200 resident-memory inversion, but these causes were not attributed.
The final current-only 20-element run ended at 1.620 GB RSS, below baseline;
this variation is precisely why a memory-neutral claim is not supported.

In a separate current-only continuous run (20, 200, 200, 200), post-work Dart heap
was 628/629/633/628 MB, and RSS for the three 200-element phases was
2.486/2.489/2.457 GB. The stable repeated tail provides no evidence of cumulative
retained growth in that bounded workload; it does not prove absence of a leak.
Peak pre-work RSS reached approximately 3.47 GB while the detailed scene/import was
being prepared. Heap queries occurred outside measured frame phases.

## Limits

The approved layout was implemented inside the existing themed editor, preserving
its fonts and surrounding UI; native captures are the reviewable result, not a
claim of a pixel-perfect whole-editor replacement. Profiling uses command-driven
selection/reveal and reorder/batch operations. Automated pointer tests cover real
Flutter gesture handling. Physical trackpad behavior and every OS input path must
not be inferred from command timings alone. Save/reopen and intermediate preview/
export fidelity are exercised by the existing shared-renderer/document tests;
this task did not alter audio/export/rendering algorithms.
