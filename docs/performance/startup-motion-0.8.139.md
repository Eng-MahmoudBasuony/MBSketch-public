# Opening pencil motion and audio — 0.8.139

The existing introduction completes a fixed 1,400 ms stroke and holds its final
pose until preparation finishes. A delayed frame advances the clock directly to
elapsed wall time. Cached recovery/recent/template JSON was also parsed on the UI
isolate. These are distinct from unqualified historical startup stall reports.

## Change and ownership

- `StartupMotion` is a pure decorative-motion policy, not preparation percentage.
  It slows toward a reserved tail during loading, finishes when ready, and caps
  a single frame's integration interval at 1/30 s. Accessibility, failure, retry,
  final-frame acknowledgement and one-shot basmala retain their existing gates.
- The painter and sound callback share an analytic sine easing calculation.
  This avoids the cubic curve solver's repeated values at slow speeds. Artwork,
  path, compositing and approved opening assets remain unchanged.
- Sound receives speed updates after framework frame completion. On macOS an
  owned AVAudioPlayer on a separate native queue receives updates at most every
  60 ms, with short native volume smoothing. Its 30 ms watchdog pauses it when
  updates have been absent for 180 ms. This works independently of Dart timers;
  it is bounded stale-motion protection, not instantaneous physical screen or
  compositor acknowledgement. Non-macOS opening audio retains its old backend.
- `ProjectStore` retains its parsers/validation but performs recovery, recent and
  template decoding using `compute` on native platforms for payloads above
  64 Ki UTF-16 units. Small payloads keep their inexpensive local parsing; this
  avoids worker overhead and preserves their existing async completion behavior. Reads and persistence
  keys/formats stay unchanged. Web `compute` does not create a background isolate.
  This does not remove the existing native preferences transport cost or make
  total parsing work disappear. There are no document/history/timeline changes.

## Native Profile comparison

The independently identified `artifacts/startup-motion/runner` loads the actual
approved artwork and original writing asset. Before-source snapshots are retained.
Both movement runs deliberately block the Dart isolate for 500 ms, then release
preparation after about four seconds. No SDK/test workloads ran during the accepted
sample windows. This is a focused opening-renderer test, not a full user-session
or physical compositor benchmark. Complete JSON and stdout are retained.

| Measurement | Before | After |
| --- | ---: | ---: |
| Largest displayed-progress sample step | 33.77% | 2.21% |
| Stroke completion | 1,406 ms | 4,791 ms |
| Preparation ready | 4,332 ms | 4,242 ms |
| UI build median / P90 | 0.122 / 0.202 ms | 0.331 / 0.501 ms |
| Raster median / P90 | 0.280 / 0.517 ms | 0.936 / 1.353 ms |
| Largest build / raster | 0.463 / 109.685 ms | 0.848 / 3.688 ms |
| Received frames | 61 | 324 |
| End RSS | 161.69 MiB | 148.27 MiB |

The candidate remains animated during loading; the baseline spends much of this
window static. These medians therefore do not prove reduced per-frame work. The
baseline cold raster outlier is not assigned a cause or claimed permanently
fixed. RSS is a process observation, not a memory-leak test. Blocking Dart still
prevents frames during the intentional block; clamping prevents the subsequent
jump rather than pretending that blocked frames can be displayed.

Native AVAudioPlayer was playing at moving-frame volume, independently paused
and silenced after the blocked isolate, resumed for the slower waiting stroke,
and was stopped/retired after completion. The durable native integration test
also verifies resume, mute and disposal. The native test harness reported a
foregrounding failure; its playback/state assertions passed. It does not prove
qualitative listening acceptance.

A separate matched native storage probe seeds **QA-only** preferences: a 2 MiB
recovery payload and four recent payloads with preserved opaque metadata. The
original user application/preferences/projects are not its inputs.

| Storage probe | Before | After |
| --- | ---: | ---: |
| Total decode/read time | 50 ms | 29 ms |
| Maximum motion-frame gap during decode | 57 ms | 10 ms |
| End RSS | 209.80 MiB | 194.11 MiB |

The final probe shows improved responsiveness. Total completion varies between
single samples (the earlier candidate took 53 ms); these runs do not establish
a general parsing-throughput improvement. A 10 ms gap remains in the final
sample; no claim of zero dropped frames on every machine/input.

## Validation

Focused regression checks pass for motion, slow loading, delayed frames, reduced
motion, artwork, default opening behavior, sound lifetime, store equivalence,
corrupt inputs, library paging and file workflows. An initial full run exposed a fake-clock wait in a tiny recent-projects fixture
  after unconditional worker dispatch. The run was stopped and preserved, not
  accepted as passing. The size-based dispatch policy fixes the underlying
  unnecessary worker overhead without weakening/skipping that fixture.

The full suite passed 1,631 checks with three existing optional skips. The later
large audio/backup preservation fixture was rerun with all three store-decoder
cases afterward; analysis remained clean. The final native integration check
passed. macOS Release built successfully as 0.8.139+204; Xcode emits a Swift
capture-ownership warning for the weak watchdog inside the strong queued
operation. The timer closure remains weak and is explicitly cancelled on stop.

Actual production `main`/`EditorWindow` also reached ready in 1,090 ms in the
independently identified QA host with empty QA preferences. Native pencil status
after readiness was stopped, volume zero. A partial reveal PNG is retained.
Screenshot readback adds work, so this is functional entry-path validation, not
a matched performance comparison. The first entry-path harness attempt used a
dynamic enum extension getter incorrectly; its diagnostic is preserved and the
corrected harness was rerun successfully. No production source changed for that
harness correction.

Results are recorded in `artifacts/startup-motion/acceptance.json`. No push,
source tag or release publication was performed.
