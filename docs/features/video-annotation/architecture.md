# Video annotation: isolated implementation boundaries

Status (2026-10-13): the independent video workspace is exposed through the
production composition root on Apple Silicon macOS. Native helpers are bundled
and do not depend on Python at runtime. Feature acceptance is still in progress;
the chronological notes below preserve earlier checkpoints, not current blockers.

Default-main sandbox UI proofs qualify entry/import/open, drawing-hand settings,
selection/move, Undo/Redo, custom-named portable copies, save and actual MP4
export. A dirty primary drawing document survives video-route cancellation and
native quit review. Real user narration was imported, trimmed from 1 to 10 seconds,
placed at 2 seconds, saved and exported with shared normalized mixing rules;
the actual AAC output correlation against the qualified reference is 0.999807.

Continuous native captures qualify 100 authored browser scroll/zoom frames:
maximum relative ink-marker drift is 1 output pixel. The production MP4 export
qualifies 840 completed-ink frames with maximum relative drift 1.075 pixels.
The second moving-hand stroke has actual drawing-audio edges within 8.46 ms
at its start and 1.67 ms at its end; qualified rest intervals decode to silence.
These controlled fixtures are not evidence for arbitrary content or subjective
listening quality. Matched longer native workloads and remaining interruption,
large-file and final Release/full-suite gates are tracked separately.

Native file panels now borrow the registrar's Flutter view and attach to that
view's window, rather than resolving a global key/main window. The default-main
proof `main-workspace-ui-proof-05` reopens a saved document in a fresh sandbox,
selects an identical relocated MP4 and reaches the prepared 15.14-second preview.
The previous disabled-button observation is retained in proof 04; one successful
retest does not establish the cause of every native-panel or automation failure.

The same proof applies original-audio volume zero and narration gain 0.5010204
through the native UI, saves a separate document, exports MP4 and verifies its
decoded AAC against those saved settings (correlation 0.999785; RMS gain ratio
0.997974). Native keyboard Undo restores the prior near-zero draft and then the
original 1/1 volumes; Redo and Save restore the exported configuration. The
original input document is preserved. Percent labels round displayed slider
values; exact zero was checked in persistence rather than inferred from a label.

Native proof 05 additionally imports `technical-pen-wheat-right-v1.png` through
the macOS PNG picker, stages the custom preview and applies to an independent
saved document. Keyboard Undo restores the default hand; Redo/Save retain all
1,771,248 original PNG bytes with the same SHA-256. This qualifies import and
persistence, not arbitrary custom-image pen-tip calibration. Cmd+Q during export
leaves the private app open; cancelling the subsequent native destination panel
reports cancellation and returns to the prepared video workspace.

The actual-helper native group passes seven tests in
`native-tracking-qualification-09.log`, including manual correction, partial
reanalysis, preservation of unrelated frames/title, one commit, Undo/Redo and
codec round-trip. The standalone worker cancellation/failure/PTS contract passes
four checks in `native-worker-contract-06.log`. Run the native group serially:
its inspector test snapshots a shared system-temporary namespace, and concurrent
inspection from another test invalidated that global snapshot in run 06.
The failed invocation of an inherit-entitled shipping helper directly from the
shell is retained separately; it exited with signal 5, so that invocation is not
shipping-runtime acceptance. Shipping helpers are qualified through their signed
sandbox parent, not this standalone shell invocation.

Additional pointer-driven target/correction review remains unqualified: the
computer-use service returned `noWindowsAvailable` for coordinate clicks/drags
while accessibility clicks and PNG import still worked. The draft was cancelled
and the private app was closed after saving; the user's primary app was untouched.
Do not interpret the attempted pointer gestures as successful application tests.

Pointer follow-up 06 recovered coordinate interaction after a fresh private-app
launch. Actual target selection and first-frame correction on the user's Android
Studio recording exposed a real bug: a manually corrected new-target anchor was
rejected by the automatic identity-anchor check, then misreported as stale.
The draft now accepts an explicit valid manual anchor while retaining rejection
of unexplained automatic transforms. The focused new-target review regression
covers preview, corrected analysis input, partial interval preservation, one
commit and Undo/Redo; existing rejection tests remain intact.

The updated default-main Release clone qualifies pointer selection, correction,
partial 0–2 second reanalysis, Apply, Save and native keyboard Undo/Redo. Saved
snapshots prove Undo removes the only target without changing source/settings/
audio/annotations, and Redo restores the exact applied document. The first UI
trial accidentally selected a neighbouring line after the correction instruction
changed modal layout; its snapshots are retained as interaction evidence, not
tracking accuracy. A clean repeated selection correctly follows flutter_lints
in eight inspected natural frames. This recording is predominantly stationary,
so those observations do not qualify arbitrary scroll/zoom or reacquisition.

Current validation: analyze-143 has no issues; foundation-45 passes; native group
10 passes seven actual-helper checks; full-suite-15 passes 1964 tests with nine
conditional skips under NATIVE_EXPORT_TEST=true; production Release build 46
passes. Full-suite-14 omitted that native-export test configuration and failed
with MissingPluginException in video_format_export_test; retained as a failed
invocation, not silently excluded. The current local catalog is 0.8.147+212,
unpublished. The fix changes draft validation, outside playback frame callbacks.

Accumulated validation after the panel ownership change: `analyze-142.log` has
no issues, `full-suite-13.log` has 1963 passing tests and eight conditional skips,
and `foundation-44.log` has 249 passing tests and five conditional native skips.
The additional native review test is executed in the seven-test native group
above; no application behavior changed after the full suite and Release build.
`main-build-45.log` builds production main in macOS Release. The release catalog
check passes for local 0.8.146+211; no public release or push was performed.

Twenty-second native performance windows use 100 detailed SVG annotations.
Detailed playback p95 frame spans were 5.85/6.33 ms on the first/repeated 1080p
runs and 5.71/7.28 ms at 4K. The empty 1080p baseline still had a 48.62 ms outlier;
translated 4K had two frames above 16.67 ms (maximum 19.43 ms). The repeated 4K
window reported fewer frame callbacks, whose cause remains unqualified. These
are engine build/raster spans and controller dispatch measurements, not physical
input-to-display latency or evidence of zero lag.

An isolated matched repeat (`native-performance-4k-long-02`) reported 2397/2402
first/repeated detailed frames, p95 5.684/5.733 ms, and 2400 translated-drag
frames with p95 5.968 ms (maximum 15.091 ms). Stationary/translated controller
dispatch p95 was 6/53 microseconds. No measured span exceeded 16.667 ms in
that repeat. The earlier cadence change and outliers did not reproduce; their
cause is not established, and both reports remain part of the evidence.

The accepted scope is preserved in `approved-plan.txt`. Existing dirty changes
were captured before work in `artifacts/video-annotation/baseline/manifest.json`,
`source-before.zip` and the working/index patches. Original user video files are
read-only inputs. No branch reset, project conversion or publication occurred.

## Ownership and dependencies

- `domain/annotation_timing.dart`: pure timing and single-hand conflict rules.
  Source duration is authoritative. Stay-visible annotations have no forced end;
  explicit hold/exit overflow and simultaneous drawing are reported without edits.
- `domain/frame_transform.dart`: finite, invertible anchor-to-presentation affine
  transform. Viewport/DPI conversion belongs to rendering, not analysis.
- `domain/tracking_path.dart`: immutable ordered actual-PTS observations and
  source/target identity. Exact displayed-frame lookup hides missing observations;
  no interpolation through cuts or gaps. Partial analysis preserves manual
  corrections and unrelated intervals, and rejects stale source/target results.
- `domain/contracts/tracking_engine.dart`: external worker contract. A request owns a
  half-open interval. An operation owns its resources and idempotent cancellation;
  the composition root owns the engine lifetime.
- `domain/tracking/tracking_session_cubit.dart`: temporary tracking draft. It borrows
  the engine, cancels superseded work, ignores late failures and successes, and
  retains the previous path if result validation fails. It does not mutate project
  state or document history. Committed document history has a separate owner in VideoDocumentCubit.

These files are not imported by the existing drawing editor. No existing drawing
serialization keys, render output, audio policy or scene durations changed.

## Existing services to reuse, with bounded extraction

`DoodleRenderer.paintScene` still paints the established board/signature/camera, then delegates ink to `paintInk`. The shared reveal loop returns `InkHandPose`; `paintHand` uses that same endpoint. Scene rendering preserves the verified pre-extraction intermediate pixels. Video paints transparent ink with source-pixel tracking, then paints the single active hand after all layers. No second hand-path calculation is introduced.

`AudioRegion`, existing immutable `AudioClip`, trim/waveform and loudness workflows
provide existing audio semantics. `resolveAudioRegions` and the drawing encoder
currently consume `ProjectPlan`; a video document must not inherit scene drawing
or transition duration. Extract genuinely shared region/mixing behavior with
contract tests rather than manufacturing a drawing project for video.

No video-player dependency exists in the current app. Select a macOS playback
adapter only after validating actual presented PTS, repeated seek, orientation,
VFR and audio clock behavior. There must be one authoritative playback clock.

## Tracking proof versus production runtime

`tool/video_annotation/` compares sparse forward/backward optical flow and CSRT
under one validity/ownership contract. OpenCV and NumPy are installed only in an
ignored local proof environment. Python is not added as a shipping dependency.
No production engine is accepted merely because the prototype imports successfully.

Both engines must hide invalid observations and require explicit relinking after
loss. Synthetic final images alone are insufficient: actual repeated-line screen
recordings exposed wrong-target matches even when sparse points and NCC appeared
valid. All failed trials remain separate under artifacts; they are never pooled
with a later candidate to claim passing coverage.

The proof uses actual decoded frame presentation timestamps from ffprobe, not
average FPS. The controlled browser scorer uses its known border as independent
ground truth; the tracking target excludes that border. This controlled fixture
is easier than arbitrary user video and cannot establish general accuracy.

OpenCV 4.10 is used for the isolated comparison. See the official
[tracking API](https://docs.opencv.org/4.10.0/dc/d6b/group__video__track.html) and
[OpenCV license](https://opencv.org/license/). Distribution packaging and the
production native dependency remain a separate acceptance gate.

## Validation and open gates

The domain/session tests are registered as `video-annotation-foundation` in the
permanent regression catalog. Its manual/native requirements remain open. Tests
prove local timing, identity, immutable state and stale-result behavior, not actual
worker termination, native playback, sound alignment or export correctness.

Before exposing the feature: accept real motion accuracy and failure handling,
qualify the shipping runtime, then integrate native playback/audio, shared drawing,
editing/history, storage/relink and actual MP4 export. Run localized/theme/widget
checks, complete shared regression suite and macOS Release build. Measure native
interaction/frame-time/memory distributions on short/long 1080p and 4K workloads.
There is no zero-lag or feature-complete claim at this stage.

## Added document and native preparation boundaries

- `VideoDocumentCubit` owns only independent committed state and bounded history.
  Applying a draft validates source/target identity and overlays current manual
  corrections, including edits made while analysis was running. Audio and other
  current document changes survive. Verified relink accepts the original digest
  and exact presentation metadata only; a different source is rejected.
- `VideoDocumentCodec` uses an independent format/version. It delegates approved
  graphic, font and audio payloads to existing codecs and preserves extension
  fields in a frozen file envelope. Unsupported versions and malformed owned
  fields fail closed. It does not embed video bytes or alter legacy project keys.
- `VideoDocumentStore` performs JSON preparation and file I/O away from the UI
  isolate, writes a sibling temporary file, and commits by rename. Replacing an
  opened file requires its previous digest; external edits detected before
  commit fail without modifying the destination. The digest check and rename
  are not an OS-wide compare-and-swap guarantee against another process racing
  in that final interval. `VideoPortableStore` additionally streams verified media into a fresh portable folder; its signed native moved-reopen proof is bounded to owned sandbox files.
- `VideoImportCubit` owns cancellable temporary import preparation and rejects
  superseded results. It borrows `VideoInspector`; it never commits a document.
- `NativeVideoInspector` owns one cancellable process and bounded metadata pipe.
  The native inspector reads compressed sample timing, sorts presentation order,
  excludes non-displayed/empty markers and hashes the source incrementally.
  Domain decoding happens off the UI isolate. File size/mtime are checked before
  and after inspection; actual SHA256 binds tracking identity to media content.
- `VideoFrameClock.swift` owns one native AVPlayer/output and its observers.
  Seek completion exposes a decoded buffer plus actual display PTS; old seeks
  are cancelled. Pause removes the clock observer and close is idempotent.
  The standalone contract uses this implementation with muted playback. It is
  registered through `VideoPlaybackPlugin`; signed Flutter sandbox probes exercise texture/ink and prepared audio on its clock. Audible quality, user-picker grants and export remain open.

The user MP4 reports AVFoundation duration 15,137,329 microseconds; the earlier
ffprobe container duration was 15,161,995 microseconds. Do not replace this with
average-FPS rounding or silently mix the two clocks. Actual player/audio/export
integration must characterize the container/priming difference before acceptance.

## Prepared overlay and native presentation evidence

`VideoInkPlan` borrows the route-owned ArtworkStore, normalizes oriented source-pixel geometry once and retains immutable plans/artwork across unrelated audio and tracking edits. Target validity is looked up only at the actual displayed-frame PTS. `VideoInkCubit` supersedes preparation without touching committed history or disposing borrowed artwork.

`VideoInkViewport` keeps the native texture stable and routes media-clock notifications to painting, with selective widget subscriptions. Drawing uses the same AVPlayer clock even while a VFR image is held; target tracking uses the held image PTS. Widgets do not analyse video or compile paths per frame.

The authored sandbox fixture's real texture, exact first/middle/last/backward seeks, stopped pause callbacks and EOF passed. Private probes are reproducible with `playback_probe.dart` and `run_playback_probe.py`. One early snapshot kept old ink while the external video texture advanced; later two probes rendered the correct transformed underline. Retain the failed snapshot and investigate presentation/capture scheduling with repeated seek/pixel checks before accepting overlay synchronization. There is no claimed root-cause fix or zero-lag result from those probes.

Matched warmed command-recording CPU (`ink-performance-02`) after hand extraction: 20 graphics before/after P95 30/26 us, P99 89/48 us, max 1364/402 us; 200 graphics P95 74/72 us, P99 100/98 us, max 148/160 us. The 200-element maximum increased by 12 us in this bounded run. These are CPU command-recording costs, not UI/GPU frame times or memory evidence.

The prior extraction passed 1759 tests with 5 skips and a macOS Release build. New hand-extraction/full-overlay gates are running separately; neither that prior build nor the private probe is a complete feature release.


## Prepared audio, portable and editing evidence

`VideoAudioPlan` retains shared `AudioRegion` trim, delay, gain and lane normalization.
`NativeVideoAudioMixer` prepares PCM before playback through bundled FFmpegKit.
An owned cancellable worker receives only required audio payload/path descriptors,
not the document's unrelated tracking index. Cancellation awaits worker exit before
cleanup. The media-session composition root must retain prepared files until the
native player releases them; `VideoMediaSession` now owns player/Cubit, prepared files, serialized item replacement and unchanged-input reuse; it borrows the mixer. Signed texture proof 08 uses this owner, while final route wiring remains pending.
`VideoAudioComposition` inserts the original video at its source time range/natural
scale and replaces audio in the same AVPlayer item. The prepared mix already includes
original gain; playback does not apply it again. No separate audio clock is used.

Native texture proofs 06/07 prepare real PCM through the shipping FFmpegKit plugin,
attach it, seek exact indexed PTS, pause and reach EOF. Proof 07 additionally saves,
moves and verifies a portable document with the actual controlled video. All playback
was muted: these results do not establish listening quality or AV offset acceptance.

Independent marker-to-ink scoring passes completed snapshots at 2.2/18/25 seconds
with maximum relative error 1.5 output pixels. The scorer rejects retained bad proof
02 at 170.5 pixels. This is a useful regression detector; it does not close the old
capture/presentation root cause, continuous-motion or arbitrary-content gates.

`VideoDrawingAnchor` freezes the actual displayed frame/target transform for a
paused gesture. `VideoAnnotationEdits` reuses complete vector preset geometry and
maps it back to the target anchor, preserving rotation and uniform zoom. Skewed or
reflected target editing fails explicitly until independently qualified. Completed
strokes commit once; pointer events do not rebuild documents. Current manual samples
and neighbouring paths win when committing partial analysis; semantic no-ops create
no history entry. These pure commands are tested, but final pointer UI is pending.

Full suite 03 passed 1774 tests with 5 skips before the subsequent isolated audio and
editing additions. Default macOS Release build 02 passed and restores the real app
entrypoint after private probe builds. Later changes still require focused/catalog
and final full-suite/native/release validation. No publication or readiness claim.


`NativeVideoMediaAccess` and `VideoMediaAccessPlugin` provide route-owned selected
file grants and opaque renewable security-scoped bookmarks. Late selection results
cannot transfer after owner close; individual releases cannot revoke another
owner's grant. Native registration/build and mocked lease contracts pass, but
actual user-picker/inherited-helper/reopened-bookmark qualification remains open.
Drawing-gated audio is explicitly rejected until motion-window preparation is
implemented; it must never silently play continuously while the hand is absent.


`VideoTransport` is an unexposed workspace component: exact VFR frame steps,
paint-driven progress and a local scrub draft with one seek on gesture completion.
Its numeric label updates at 10 Hz while ink/progress remain media-clock driven.
The reused `VideoPlaybackRepaint` bridge owns only a UI subscription. Slider
semantics include current/increased/decreased time; focused widget coverage
retains the existing viewport paused-seek behavior. Final responsive/RTL/keyboard
workspace composition and actual interaction performance remain pending.


The private signed `media-access-proof-01` now selects the user's original Android
Studio MP4 through actual NSOpenPanel, runs the inherited native inspector on
that external Downloads file and restores its app-scoped bookmark after restarting
the same app. Both report 453 exact indexed frames and the original digest; a
separate streaming digest check confirms the original is unchanged. This closes
the bounded selected/read/restart case, not moved-file bookmark, permission denial,
shipping helper packaging or final-workspace import acceptance. The old report
field `originalReadOnly` describes probe behavior, not an enforced write denial;
the durable probe now names that evidence `sourceNotWrittenByProbe`.


The unexposed `VideoWorkspaceSession` now composes document history, media/PCM,
artwork, prepared ink, shared drawing drafts and paused-frame editing. It rejects
source/target/revision changes at completion synchronously, because Cubit stream
notifications are asynchronous; this is additional validation, not a reliance on
widget rebuild timing. Root teardown attempts every unrelated owner even when
native teardown reports a failure. Timing-property drafts preserve IDs, exit
configuration and target references, report overflow without truncation, and
apply once; no-op/locked/stale cases are covered. New target drafts retain
unrelated edits but require an identity transform at the anchor. Rebinding an
already tracked graphic still requires explicit coordinate conversion and is
currently rejected instead of moving artwork silently.

Focused pointer tests prove fitted source coordinates, one Undo, and cancellation
after a seek. The unexposed workspace body reuses DrawingToolbar/DrawingSurface;
LTR/RTL widget tests retain texture and annotation-list element identity during
clock ticks. This is bounded build/interaction coverage, not native performance
acceptance or final responsive/keyboard/property-panel completion. Foundation
catalog run 09 passed 69 tests with one explicit native opt-in skip. Analysis40
passed; suite04 is still running and predates later decoder/schedule additions.

VideoExportSchedule keeps exact rational output times and compares rational source
PTS at rounded microsecond boundaries. Three timing tests pass, including a source
frame fractionally in the future. NativeVideoFrameDecoder owns a sequential
AVAssetReader helper, bounds one immutable RGBA frame cache and error output,
validates source dimensions/indexed PTS, rejects backward/concurrent reads and
terminates its worker on close. The actual controlled VFR recording passes first,
held, middle and last frame reads. The helper links only Apple system libraries.
This is a decoder/schedule foundation: source digest revalidation before export,
shared ink composition, encoder final-sample duration, audio, cancellation/failure
fixtures, sandbox packaging and actual MP4 parity remain required.


## Latest export and review increment (2026-10-12)

`VideoExportFrames` owns one sequential frame reader and one decoded source-image
cache. Held VFR frames reuse that image while raw-clock ink continues to progress.
The same VideoInkRenderer is used as in preview; playback itself never decodes or
plans export frames. Pending reads cancel before yielding a partial image. Source
content/index/duration are verified before and after encoding. The export owner
releases preparation resources before transferring an unpublished result.

The frame-pipe function was extracted unchanged from the existing video encoder
into `infrastructure/ffmpeg_frame_pipe.dart`. Both drawing export and independent
video export use the existing bundled FFmpegKit transport. Six legacy native
encoder contracts passed after the extraction, including ProRes/transparency,
MP4, exact rate/dimensions and cancellation. Final accumulated gates still apply.

FFmpeg duration-based truncation dropped the final sample in the first fractional
proof. The corrected encoder supplies rational output timestamps and sets only
the terminal packet duration, preserving all frames and the exact source end;
B-frame reordering is disabled for this qualified MP4 path. Short frame streams
fail and never transfer a staged file. Odd source dimensions currently fail
explicitly rather than silently padding/cropping an unqualified output.

Actual signed sandbox export proof01 produced 900 H.264 frames at 1182×960 with
video and container duration 29.981667 seconds, matching the native source
29,981,667 microseconds. Offline wall time was 11,453ms, not a UI frame-time
measurement. Three completed marker/ink captures pass with maximum relative
error 1.5 pixels. The muxed AAC controlled-tone signal starts at 1.000083333s and
ends at 2.9999375s; gain relative error is 0.00140484 (0.1405%). These measurements
qualify only the authored recording/tone; actual narration listening, continuous
hand parity, original-track priming, orientation and large workloads remain open.

`VideoTrackingReview` owns only its TrackingSessionCubit; document/history and
engine are borrowed. Multiple analysed intervals and manual corrections remain
local until one apply. Unrelated committed corrections and metadata survive;
a concurrently changed manual correction at the same frame rejects the draft.
An analysis explicitly reports whether it was accepted, so cancellation cannot
be mistaken for a completed interval. Analysis is absent from playback callbacks.

The target-selection dialog reuses DrawingSurface with an independently owned
rectangle draft. It rounds source-pixel bounds outwards, clips to source bounds,
rejects tiny regions and requires the content viewport to contain the target.
Selection, cancellation and pointer movement have no document history side effects.
Confirmation checks the current paused frame synchronously; RTL/LTR fitted-pointer
and seek-interruption tests pass. This dialog is not yet connected to a shipping
tracking-review route.

The timing dialog reuses NumericField and a route-local VideoTimingDraftCubit.
All numeric conversion/validation uses AnnotationTiming.durationFromSeconds.
Optional hold/exit fields start disabled for stay-visible annotations. Invalid
editing buffers disable Apply; overflow is reported and remains explicit.
Rapid field intents merge against current Cubit state, not a stale widget closure;
a regression reproduces changing draw duration then toggling exit before a rebuild.
Relinking the source invalidates an open properties draft. Apply is one Undo;
Cancel leaves the document untouched. English/Arabic labels use AppStrings.

Analysis55 passed. Catalog12 passed 90 tests with two explicit native opt-in skips
before the last target-selection/cancel-result additions. Full suite04 passed1791
with five conditional skips before this increment; suite05 and default Release08
are running against the current source. Default Release07 passed and restored
main.dart after the private export probe. No public release/version or push is
authorized. `artifacts/video-annotation/VALIDATION.json` retains featureComplete
and appWorkspaceAvailable as false and records remaining gates and evidence.


### Private workspace UI smoke and manual correction (2026-10-12)

The signed isolated workspace route imported the original external Android Studio.mp4 through NSOpenPanel. Target selection, native analysis (453 indexed frames, 432 valid), a tracked line, playback, seek, Undo/Redo and route teardown were exercised through the actual UI. The source fingerprint remained unchanged. Evidence: `artifacts/video-annotation/native-workspace-proof-01/validation.json`. This is a bounded private smoke, not public navigation, tracking accuracy, audible quality or matched performance acceptance. The default main.dart Release was restored and built successfully (release-build-09.log).

Manual box correction now uses pure TrackingCorrection geometry and the shared DrawingSurface/selection controller. Review owns the manual point; document history remains untouched until Apply. Corrections are addressed to the exact paused PTS, stay within the content viewport and preserve manual origin during subsequent analysis. The native UI correction/reanalysis workflow remains a required gate. Four geometry/LTR/RTL tests passed (manual-correction-tests-02.log). The first run exposed a scrolled-off test control and a missing disabled-intent guard; both were corrected without weakening assertions. Outline snapshot teardown now runs asynchronous owner close outside the widget fake clock; five outline/import tests passed. Failed runs are retained.

Full suite 05 passed 1830 tests with six conditional skips before the correction implementation; it is not the completed-source final gate. Shipping save/open/relink, audio/library/editor workflows, helper packaging, continuous early hand/texture qualification and long 1080p/4K frame/latency/memory measurements remain incomplete. No public release or ready claim follows from these probes.


### Independent sandbox files and route exit (2026-10-12)

VideoDocumentFile and the small VideoDocumentPersistence contract now live at the
model/application boundary; the original codec/store re-export their public names.
VideoSaveCubit borrows immutable history and persistence, owns its saved snapshot
and pending write, and retains edits made while saving. VideoWorkspaceFiles owns
native document leases/save state and borrows the source importer. Root composition
closes both owners concurrently, cancelling either picker before awaiting a file
open that may be waiting on source selection. Views dispatch file intents; no file
read/encode/replace occurs in builds or playback callbacks.

The separate VideoDocumentAccessPlugin coordinates reads/atomic writes on a serial
background queue under the selected file's security scope. Dart codec work runs
in an isolate. Parent-directory permission is not assumed. Content digests reject
external edits; fresh saves do not silently replace existing files. Save As sets
the supported type before supplying a filename stem, preventing duplicate suffixes.
Opaque bookmarks remain document data and are never included in diagnostic output.

Private signed native-workspace-proof-04 exercised create, replace after drawing,
external-edit rejection with unchanged digest, Save As recovery and route teardown.
Private proof-05 reopened that real file through NSOpenPanel, explicitly selected
the same source under its new private app identity, restored one annotation with
revision zero/no dummy Undo, saved a new copy and released route resources. Its
report records unchanged source and no save error. Decoded files differ only in
source bookmark metadata; the saved suffix appears once. These probes do not prove
shipping-identity bookmark restoration, native application quit protection, portable
UI, audio listening, continuous reveal parity or long workload performance.

The regression catalog now includes save/open/native access and exit guard tests.
files-exit-tests-13 passed 19, analyze-71 passed, and foundation-16 passed 130 with
three explicit conditional native skips. Default main.dart Release13 passed before
the final cancel-message correction; full-suite05 remains the prior-source gate.
Earlier failures are retained: an invalid SVG test fixture was replaced with the
existing renderer fixture, isolate transfer is checked by serialized content rather
than object identity, and real/fake async widget zones are flushed explicitly.
The test file-access fake throws if its lease closes early; it does not invoke a
test-framework guarded assertion from a real async callback.

VideoWorkspaceExitGuard preserves the route on Cancel, cancelled Save destination,
failed write or newer edits during save. Destination cancellation is no longer
reported as a write error. Save and Discard are route interactions only; committed
history belongs to the document. PopScope does not protect native window close or
application quit: that shipping integration remains an explicit required gate.

### Geometry draft checkpoint

`VideoGeometryDraftCubit` borrows committed history and owns only annotation geometry. Pure `VideoAnnotationEdits.changeGeometry` validates inputs and preserves artwork, timing, target and exit settings. Shared numeric fields display a route-local draft; applying commits once, resetting is a no-op, and stale source/item replacement fails explicitly. List actions reuse timing, geometry and deletion intents; deletion has one Undo. Canvas dragging and library image sizing remain separate pending work.

Eight focused tests pass across pure draft, RTL/LTR dialog and workspace menu behavior (`geometry-tests-05.log`). Analyze 74 passes. Private macOS probe 06 observed actual Y=600 input, matching preview movement, Undo/Redo, delete/Undo and save; decoded saved JSON changes only graphic Y while retaining SVG/timing. The first automation entry appended text and AX setValue did not dispatch Flutter onChanged; corrected by selecting text and typing. The runner timed out before route teardown, so this is bounded interaction evidence, not a complete native gate. See `native-workspace-proof-06/geometry-observation.json`. Default Release 15 passes but predates the latest rotation conversion ordering; final shared/full-suite/Release/performance gates remain pending.

Private probe 07 subsequently reopened the geometry save with verified same-content relink, displayed Y=600 in the actual properties dialog, and exited successfully. Its report verifies source unchanged, no unsaved changes and route resources released. This repeat used the private 06 binary, so newer audio intents remain covered by focused tests only. Audio document edits now form a pure independent commit API; seven focused audio/session tests and Analyze 75 pass. Audio import UI, audition integration and qualified pencil gating are still pending.


### Audio import, first-use sandbox repair and shared leveling (2026-10-13)

`AudioFileReader` and `SceneAudioFile` separate actual file bytes/size checks,
background base64 work and borrowed waveform decoding from audio document intents.
`scene_audio_rules.dart` retains the existing narration validation/arrangement API
through its old re-export. `AudioVolumeControl` is the shared localized gain row.
`VideoAudioDraftCubit` owns a temporary immutable audio snapshot; original gain,
import, trim and position edits remain outside document history until one Apply.
Changing audio never re-analyzes tracking. The trim UI and native audition use the
existing `AudioTrimEditor`; widget tests preserve RTL/LTR invalid-input, cancelled
picker, no-op and single-Undo behavior.

Private native audio probes 08/09 failed actual first-use import although their
route teardown succeeded. A standard Bloc error observation in the private probe
revealed `PathNotFoundException`: `getTemporaryDirectory` returned a fresh sandbox
cache path that did not exist. Waveform and loudness codecs now create the root
before creating their owned child, cleaning each child on success/failure. Durable
default codec-boundary and native CLI decoding tests cover both services; failed
logs and probe09 diagnostic are retained. This is a shared initialization fix, not
an approved-source or artwork exception.

Private native probe10 imported the approved m4a through NSOpenPanel, rendered its
13.376-second waveform, auditioned a 1..11-second trim, placed it at second2 and
set gain to 0.49489795918367346. Apply, Undo, Redo, actual Save and playback to the
video end were exercised. Saved bytes matched the original approved m4a. Native
prepared stereo PCM was 48kHz/29.9816667s with zero RMS before second1.9 and after
second12.1, nonzero signal during2..12. Probe10 reports revision3, saved/no pending
changes, unchanged video source and released route resources. This proves the
bounded UI/PCM workflow, not audible-quality acceptance or UI performance.

`NarrationLevelingDocument` is the actual editor/video variation boundary: small
captured-entry, currency, change-stream and atomic-acceptance contract.
`AudioLevelingDraftCubit` owns the unchanged measurement/cancellation/cache policy
and borrows this boundary, waveforms and native engine. `AudioLevelingCubit` keeps
the original editor constructor/snapshot API. Editor implementation uses existing
history; video implementation accepts into the outer audio draft. Both use
`validatePreparedNarration`; unchanged matching audio has an accepted no-op with no
history. Shared contract tests cover unchanged clips, timing/backup preservation,
stale cancellation and borrowed owner lifetime. The same responsive leveling
dialog is reused; video wording identifies added narration explicitly.

Full-suite06 ended with a ten-minute retained-focus test timeout plus an unfinished
fixture pump conflict. Its exact test passed independently, and the complete focus
plus library files subsequently passed40 tests in2:17. These repeats do not explain
or erase the failed whole-suite gate. Current full-suite/native/default-Release and
matched long1080p/4K performance acceptance remain required. Public workspace
navigation, packaged helpers, canvas selection/drag, library, drawing-gated pencil,
export/portable UI and native application-quit protection remain incomplete.

### Real narration leveling evidence and remaining gates

The signed private sandbox workflow 10 imported the approved narration using the actual file picker, exercised the existing waveform/trim editor, saved and reopened its start at 2 seconds, source trim from 1 to 11 seconds and gain. The decoded native preview mix was silent before and after that interval. Its teardown report completed and the source video remained unchanged.

Workflow 11 reopened that independent document, exercised before/after audition controls and the existing loudness UI, applied leveling to the outer draft and saved a new independent file. Measurement of the saved native-prepared payload gave -15.99 LUFS and -2.31 dBTP; the full original recording and its previous trim/gain remain in `beforeLeveling`. The workflow exceeded the private runner's 900-second deadline before a teardown report, so it does **not** establish complete route release, main-workspace playback or listener acceptance. Later Undo/Redo/Back clicks after the timeout are not accepted evidence. Failed run artifacts are retained.

Pure video narration mapping and prepared-payload validation now reside in `video_narration_rules.dart`; the owner adapter depends on the outer draft, while the draft depends only on those pure rules. This removes their circular dependency without changing document semantics. A document-specific `FormatException` on leveling Apply remains visible in the review, returns false and creates no successful apply; its focused contract also verifies the retained results and retry path.

The current narration contract passes 27 tests with one explicit conditional skip. The previous 178-test video foundation, analysis and default Release build passed before the final guard/extraction. The accumulated suite still requires a successful rerun: suite 06 timed out in the focus/library workflow, despite the exact focused repeat and all 40 focus/library tests passing independently. No shipping, zero-lag or complete feature acceptance is claimed.

Private signed sandbox workflow 12 subsequently reopened the saved leveled recording on the final audio-owner/guard source, verified same-content video relink, displayed start=2 seconds and gain=100%, cancelled its audio draft without an edit, played from 0 to 29.98 seconds, saved the verified relink and completed route teardown. Its report confirms unchanged source, no unsaved changes/save error and released resources. The saved source payload measurement remains the run-11 result; run 12 does not establish listener acceptance, the 40 ms sync budget or frame-time performance. Default main.dart Release 21 (191.1 MB) and analyze 87 pass. Full suite 07 is running; the prior timeout is retained until the complete gate is resolved.

### Integration constraints identified during the audio checkpoint

The root drawing editor currently owns the application's `AppLifecycleListener` exit callback. Video's route guard alone must not be mistaken for an application/window-close guard. Public composition must protect both independent unsaved documents, pending writes and export work, without duplicating or bypassing the existing drawing-editor exit policy. Native window-close behavior still needs an actual signed-app check.

Export's staged `EncodedVideo` owns its unpublished file. A public output destination must stream/copy that file under a selected-file grant and publish atomically; it must not load a long/4K MP4 into a MethodChannel byte array or assume directory permission from a selected Save URL. Route teardown must cancel and await export before releasing borrowed source grants. These are remaining implementation requirements, not currently available UI features.

Canvas editing must reuse the committed annotation order, source-pixel geometry and tracking transform, including lost/clipped targets and timed exits. Move drafts should not rebuild or commit the document per pointer event, and must retain a shared-rendered temporary preview until its single history commit is prepared. Library insertion remains a separate pending input path; it must use the same annotation validation and commit boundary.

Preservation comparison 06 checks all 4703 baseline files with no missing files. Fourteen existing files differ at the documented shared boundaries; newly added feature files are outside that archive. It does not assert runtime or output equivalence.

### Held-frame drawing clock correction

A new drawing during paused VFR playback previously used the displayed image PTS as its start time. That image can be held while the AVPlayer clock has advanced, so a later new drawing could incorrectly begin at an earlier time. `VideoDrawingState` now captures the paused clock independently from `VideoDrawingAnchor.frame`: tracking/geometry use image PTS, while annotation timing uses the paused clock. Completion validates both identities before committing. Playing clock-only ticks still do not rebuild gesture drafts.

The focused session/surface tests pass (vfr-drawing-clock-tests-01.log: 3 tests), covering a held image, 0/50/100 percent reveal, one Undo, stale clocks and established seek/target invalidation. The permanent foundation contract records the native/manual held-frame gate. `tool/video_annotation/vfr_drawing_probe.dart` is an isolated native controller/serialization probe prepared for execution; it does not constitute evidence until its actual signed run succeeds. Release 21 and native audio proof 12 predate this drawing correction. Full suite 07 started before this source change and is therefore an intermediate regression investigation, not a final completed-source acceptance gate. A final full suite and Release are required after the remaining integration work.

### Held-frame native clock and audio edit pause checkpoint

The stricter signed native probe (`native-vfr-drawing-proof-02/validation.json`)
waited for at least a 10 ms held-image gap: displayed PTS 13,333 us, paused clock
25,038 us. Annotation commit and codec round-trip both retained 25,038 us;
one Undo restored the original document and route resources were released.
This qualifies the native controller/serialization boundary only, not manual
stroke handling, continuous visual parity, 40 ms audio sync or performance.
The first probe captured only a 44 us gap and remains as weaker historical evidence.

`VideoWorkspaceSession.prepareAudioEdit` now owns pause/readiness/source checks
before the route opens the borrowed audio draft. The route also rejects a replaced
workspace after awaiting native pause. Failed pause, unprepared media and a closed
workspace cannot open audition or mutate history; an ended source uses its actual
duration rather than the last image PTS. Focused tests passed 7 cases, including
existing VFR drawing tests. The first test run used an unindexed fixture PTS and
failed correctly; the fixture input was corrected without weakening validation.
The foundation contract passed 183 tests with 3 conditional native skips;
`flutter analyze` passed (8.9 s). Default Release 22 is being restored after the
private probe build. Full-suite 07 passed the earlier failing focus case in both
languages, but is an intermediate snapshot because source changed during its run.
Final full-suite/native/manual gates remain required before shipping the workspace.

### Acknowledged native pause and export ownership checkpoint

`VideoPlayback.pause` can return the stopped frame. The native implementation now
captures AVPlayer.currentTime after stopping and returns the displayed image PTS
plus clock in one acknowledgement; `pausing` does not enable drawing or transport
editing. Playback/session generations reject late snapshots after seek/source
replacement. Pause failure attempts to stop native playback and retains errors.
The signed native probe 03 passed (PTS 13,333 us, stopped clock and serialized mark
25,355 us). Focused pause/session/transport tests passed 21 cases. Default macOS
Release 23 passed at 191.1 MB; this predates the following export-controller source.

Full-suite 07 finished with 1,890 passed and 7 conditional skips in 43:25. Its
previously failing Arabic focus case passed, but a single quieter rerun does not
establish the earlier timeout's root cause. It started before the pause/VFR and
export-controller changes, so it is an intermediate compatibility checkpoint,
not the final completed-source full-suite gate.

`VideoExportCubit` owns an immutable captured render job and unpublished encoded
output, borrowing factories/platform publication. `VideoExportOperation` satisfies
the small cancellable rendering contract. Selected-file publication is an external
boundary that must stream/atomically commit before returning a successful path.
The controller throttles progress to 100 ms, rejects concurrent starts, cancels
jobs on close and awaits publication before releasing staging. Cancellation after
an atomic commit retains the successful path; I/O failures remain failures even
when cancellation was requested. Cleanup failures retain any committed path and
report failure rather than claiming clean success. Eight export-owner/operation
tests passed. Native selected-file publisher and export UI are not implemented;
this is foundation lifecycle coverage, not a user-available export feature.

### Native selected-file streaming publication checkpoint

`NativeVideoExportPublisher` sends source paths, file-grant tokens and receipts,
never an MP4 byte array across the method channel. Each publication owns a unique
native owner, borrowing encoded staging until copy and grant disposal finish.
`VideoExportFilesPlugin` hashes and streams with a fixed 1 MiB buffer on its native
I/O queue. It retains the selected-file scope, checks existing destination content
before coordinated replacement and atomically publishes a staged file. Cancellation
is checked before commit; a late cancellation cannot remove committed output.
Native jobs are counted before scope release and cancellation uses a protected flag.
A disposal failure retains the committed path in a typed failure; export state
reports failure and the existing file path rather than falsely implying no output.
Cancelling a completed publication does not create an orphan native owner.

Actual signed sandbox new-file proof 02 and generated-fixture replacement proof 04
both passed. SHA-256 matched the prepared MP4 exactly:
`5344d6b39ac7c1b7e3af9fc27fc7ddc722c64d691f11696f220de7079bdece47`.
The 394,876-byte result is H.264 1182x960 (900 frames), AAC 48 kHz stereo, duration
29.981667 s. This proves publication of an already encoded fixture, not integrated
workspace export, large-file memory behavior, cancellation during native copy or
continuous audio/render parity. No user file was replaced: proof 04 used only a
60-byte explicitly generated disposable fixture in its fresh artifact directory.

Failed proof 01 retained its report: the test harness captured Widget State in an
Isolate closure before invoking native publication; its digest helper now captures
only a string path in a top-level function. Proof 03 timed out before automation
acknowledged the Replace dialog and its generated fixture is retained. Binding
fresh proof 04 by exact bundle identifier succeeded; the timeout was not weakened
or presented as successful native evidence. Default Release 25 passed (191.2 MB)
before the final Dart post-commit-failure/late-cancel correction. Fifteen focused
publisher/export tests passed. Native copy/picker cancellation, external destination
change and long-file measurements remain manual acceptance gates. The publisher
exists but is not connected to the workspace export UI yet.

Preservation checkpoint 07 compares all 4,703 pre-task archived files: none missing.
The Xcode project registration is a separate scoped change; the original archive
did not include the Xcode project file. Hash preservation does not establish
runtime compatibility for either archived or unarchived configuration.

### Private workspace export UI and actual narration checkpoint

`VideoExportDialog` borrows the export Cubit and reuses `ExportProgressContent`.
It blocks route pop during work, allows cancellation, and retains a published
path when cleanup reports failure. Workspace export waits for acknowledged pause,
then captures the current immutable document. Route composition releases export
before native source grants; the native publisher remains explicitly caller owned.
The public feature entry remains unavailable pending the other acceptance gates.

Signed workspace proof 13 exported the reopened leveled narration from the app-bar
through the native destination picker. It completed route teardown, retained
revision zero and source content, and produced H.264 1182x960/900 frames with AAC
48 kHz stereo at 29.981667 s. Decoded output at 2–12 s correlates 0.999723 with the
10 s approved trim reference; RMS differs by 0.3131%, with silence before/after.
This is actual integrated audio export evidence, not listener acceptance,
continuous audiovisual sync, drawing hand parity or long-file performance.
Eight export-dialog/session tests passed. Foundation 27 passed 202 tests with
3 opt-in conditional skips. Analyze 99 passed; default Release 27 passed (191.2 MB).
These checks precede the following precise timeline-seek change.

### Preserve media-clock seeks inside held VFR frames

`VideoSource.seekTimeAt` uses the exact rational source PTS at indexed boundaries,
including existing frame-button behavior. A time inside a held image uses its
requested media clock plus source origin, rather than snapping to image start.
EOF still seeks the final readable frame boundary. Neither frame indexing nor
export frame sampling changes. Playback and audio replacement share this policy.

The standalone native clock proof `native-clock-precise-seek-01.json` sought clock
846,666 us inside the 813,333 us image and returned both values exactly, alongside
the existing exact rational seek, held playback, supersession, pause and EOF checks.
It was muted and outside Flutter; UI/texture and audible synchronization gates
remain separate. Focused tests additionally preserve a four-second clock inside
a ten-second held image across native item replacement.

Precise-seek focused tests 02 passed 13 cases. Foundation 28 passed 205 tests with
3 opt-in conditional skips; Analyze 100 and default Release 28 (191.2 MB) passed.
This remains a focused/private checkpoint, not completion of remaining native,
performance, shipping composition, library, pencil and application-exit gates.

Combined private workspace probe 14 was cancelled before importing a document:
the native picker remained pending without a visible panel. Its failing report is
retained (`No workspace was imported`, route released). Fresh probe 15 displayed
the picker after waiting for its visible state, reopened the independently authored
combined fixture and reached the 0.31 s hand/reveal frame. This successful retry
alone does not identify the earlier picker failure's root cause.

Combined private workspace proof 15 completed: one untracked line and the leveled
actual narration, native seek to 0.31 s, playback to EOF, UI MP4 export and route
release. Document revision stayed zero and original source content was retained.
The exported intermediate frame shows the hand at the line tip. Decoded AAC again
correlates 0.999723 with the reference, RMS difference 0.3131%, silence before/after.
A single untracked line does not qualify continuous tracked-hand parity or timing.
Default main.dart Release 29 was restored and passed (191.2 MB).

Probe harness cleanup had a separate end-of-command assumption in its pgrep
pattern: private processes 13/15 remained after their reports. Both known private
PIDs were explicitly stopped. The harness now matches only the regex-escaped
fresh executable path while tolerating launch arguments. Its Python regression
passes, including a differently named private probe and user-app exclusion; actual
corrected-harness teardown needs a native rerun. This is not evidence that the
remaining native picker failure was caused by those processes.

Corrected harness native proof 16 passed import/Discard/route teardown; process
verification confirms private PID 20340 exited and user app PID 13315 remained.
This closes the specific probe-process cleanup check, not the picker failure root.

### Edited presentation timing and bounded preparation (2026-10-13)

A valid 120-second H.264/B-frame fixture failed inspection: compressed stored
media PTS began at 66,667 us and ended beyond movie duration, while its track
edit mapped that range to 0..120 seconds. Both compressed inspection and decoded
frame transport now use CMSampleBufferGetOutputPresentationTimeStamp, preserving
rational ticks on AVPlayer's edited presentation timeline. No duration constraint
was relaxed. The original failing diagnostics remain under inspector-duration-*
and performance-1080p-inspector-01/02.

The durable synthetic b-frame-edit-list.mp4 fixture is 96x64/30fps/2 seconds,
with generated-source provenance. Package 05 fails on this exact fixture; rebuilt
private package 06 indexes it correctly. Native opt-in tests 02 pass all 60 frame
reads plus established browser VFR indexing/decoder/cancellation (4 cases). Run
these file-lifetime checks with --concurrency=1: the retained initial failure was
caused by a parallel test's temporary inspection directory disappearing between
global directory snapshots, not a leaked owned file. The shared native playback
clock passes first/middle/last/backward, held-clock, pause/supersession and EOF on
both 1080p and 4K long sources.

VideoInkPlan now caches reveal styles by SVG content within one preparation and
yields between batches of 16 visited annotations. It retains IDs, order, geometry,
shared artwork ownership and changed-SVG invalidation. Its cancellation regression
requires an actual event-loop turn even for cached preparation. Four focused ink
cases pass. This feature-local change does not modify the existing renderer.

The private performance probe waits for Release's approximately one-second timing
batches and filters frames by raster-finish wall-time. A probe-owned ticker observes
preparation gaps and is disposed before playback measurements. Earlier short-flush
runs remain exploratory; qualified pairs are performance-comparison-01.json.

| Matched source | Preparation before/after | Largest preparation tick gap before/after | After detailed-play P95/max | After seek P95 |
|---|---:|---:|---:|---:|
| 1080p120s | 52.30 ms / 24.97 ms | 36.01 ms / 9.68 ms | 4.15 ms / 12.20 ms | 71.28 ms |
| 4K120s | 62.05 ms / 29.74 ms | 49.05 ms / 16.31 ms | 4.26 ms / 11.36 ms | 261.84 ms |
| User15s | 66.24 ms / 29.06 ms | 43.09 ms / 13.89 ms | 4.34 ms / 17.39 ms | 34.33 ms |

Each source has one paired private muted Release run, 100 marks of 256 segments,
three 5-second playback windows and eight random native seek acknowledgements
per window. Full distributions/outliers and phase-aligned native process RSS are
retained in the comparison JSON; RSS alone cannot establish retained Dart heap or
a leak. This is long-source navigation, not full-duration playback or a long-run
memory soak. Build/raster timings do not measure GPU display or pointer latency;
seek acknowledgement does not establish first-visible-pixel latency. 4K exact
random seeks still reach about 262 ms even with no overlay, and an empty-overlay
4K frame outlier remains. No zero-lag or final feature acceptance is claimed.


### Drawing sound checkpoint: actual native PCM and manual loss

Drawing activity is prepared from the shared renderer's pen interval and exact
source-frame tracking validity. The workspace owns one immutable activity cache;
audio/title edits reuse it, while source, targets, ink and drawing settings
invalidate it. Tracking analysis never runs during mixing or frame painting.
VideoMediaSession pauses before lazy activity preparation, rejects stale work,
and retains native installed-item bookkeeping even after superseded handoffs.
Drawing and narration validate their own overlap lanes; outer audio Apply still
commits once. Preview and export receive the same prepared activity windows.

The signed native proof01 exposed a real >50ms packet tail: FFmpeg eval=frame
was using large decoded WAV batches. Shared AudioRegion now subdivides only
gated audio into 256 samples at 48kHz (5.33ms); ordinary narration keeps its
existing filter chain. Proof02 and proof03 use the approved writing_pencil.wav
through the bundled FFmpegKit mixer and AVPlayer. With a 15ms outside guard,
PCM is exactly silent outside activity. Actual first/last signals are 0.501354s
and 9.503854s for a 0.5–9.5s window. Stable RMS gain is 1.000178 of the intended
level; maximum stable error is less than one PCM16 count. Channel-matched
reference conversion preserves equal-power mono-to-stereo semantics. An initial
relative-waveform criterion failed on low-level PCM quantization; that score is
retained, alongside absolute quantization and independently bounded RMS gain.
The scoring tests reject biased gain and packet tails; tolerances were not
expanded to hide the original delayed sound.

Proof03 authors manual LOST samples during 2.5–3.5s. Actual source-frame windows
become 0.5–2.508333s and 3.521667–9.5s. All three native mixes (initial, lost,
Undo) pass PCM scoring; Undo restores the original tracking object and sound
windows. This qualifies native gating/history, not automatic loss detection.
These private probes are muted: listening, looping, concurrent narration level,
partial viewport visibility and continuous 40ms audiovisual sync remain open.

Focused permanent cadence gates pass12, foundation31 passes213 with four
conditional native skips, and analyze109 passes. Full-suite08 ended1898 passed,
33 skipped, one failure because its invocation omitted NATIVE_EXPORT_TEST and
attempted FFmpegKit in the test isolate; the affected export test passes with
the proper CLI define in shared-gates06. Full-suite09 uses the prescribed define
and sequential execution; its result must be recorded before final acceptance.
Default main.dart Release32 passed; Release33 restores it after the latest
private proof. The feature remains private and incomplete: neither these gates
nor PCM scoring authorizes exposing or publishing an unfinished workspace.


### Library insertion checkpoint

VideoLibraryDraftCubit borrows document, playback and ArtworkStore; it owns only
paused-frame asset/placement state and two invalidation subscriptions. Late asset
reads are discarded after supersession or close. No selected-box event mutates
history or rebuilds playback. LibraryCatalogGrid now permits a read-only consumer
without mutation callbacks; its existing editable callers retain their menus.
Built-in asset reading is injected at route composition; the private workspace
borrows a separately owned LibraryCubit and closes it at the composition boundary.
The insertion dialog reuses the shared paged catalog and rectangle DrawingSurface.
It contains the original proportions in the user's box, previews the borrowed
prepared picture and commits a fresh asset ID once, preserving SVG/font/unknown
payload, existing marks, source and target data. Target inverse geometry supports
the qualified rotation/uniform-zoom transform and rejects unsupported affine skew.

Library-catalog-tests02 passes35 existing/new cases, insertion-tests01 passes8
including drawing-session/workspace preservation, and dialog-tests04 passes4
cancel/apply cases in RTL/LTR. Tests01/diagnostic02 initially hung because the test
created LibraryCubit's pending Future in FakeAsync then awaited it in runAsync;
construction moved into the same real async scope. Tests03 then checked the dialog
result before real-zone subscription cancellation completed; tests04 drain that
queue before asserting the returned result. These are test scheduler corrections,
not evidence of an application stall; failure logs remain retained.

Native-library-ui-proof01 verifies actual sandbox source picker, built-in Square
selection, source-space placement preview, application, playback to18.6s, one Undo
and Redo, dirty-route confirmation/discard and complete resource release. Its report
has revision3, one untracked mark and an unchanged source fingerprint. Placement
and completed screenshots are retained. This is not saved-library, linked target,
portable save, overlay-export, continuous hand or measured drag latency acceptance.
Canvas selection/direct dragging and the final app navigation/package remain open.
Analyze112 passes and default Release34 is rebuilding after the private probe.
Full-suite09 began before these library edits; it is an intermediate shared-audio
check, not acceptance of the complete final feature source.

### Canvas movement checkpoint (private, incomplete)

`VideoCanvasHitTest` is pure and uses reverse committed compositing order,
source pixels, rotation, target viewport clipping and exact displayed tracking
PTS. Hidden/locked/lost/exiting items cannot capture a geometry gesture; exit
geometry is edited at a stable prior drawing/hold frame. `VideoCanvasMoveCubit`
borrows document/playback/compiled ink, owns only temporary geometry and three
subscriptions, and rejects current-owner changes at every intent boundary.
Pointer movement translates an existing compiled picture without document
history or ink compilation. Release commits once through the existing geometry
mutation and retains the translated preview until replacement preparation
finishes. Cancellation/no-op creates no history. Preview-only selection outlines
use shared graphic corners and theme colors; export has no selection overlay.

`canvas-move-tests-04.log` passed 11 tests including pixel equality between
transient translation and committed rendering at intermediate reveal/tracked
frames. `native-canvas-move-proof-01` verifies an untracked line moved in the
signed sandbox UI, one-step Undo/Redo, unchanged original source and route
resource release. Native tool switching shifted the viewport because stroke
controls changed toolbar intrinsic height. A workspace-local reserved accessible
row fixes that layout change; `canvas-move-tests-05.log` verifies unchanged texture
rectangles across tools in RTL/LTR (8 passed including related movement/render
checks). Native confirmation of the reserved row and real pointer/display
latency remain separate gates. Controller-driven cadence probes are not native
input-to-photon measurements. Inspector selection linkage remains unfinished.

`full-suite-09.log`: 1925 passed, 8 conditional skips, 39m49s with the proper
native export CLI define. This is an intermediate checkpoint started before the
latest library/canvas source, not final acceptance. `analyze-119.log` passed;
foundation contract 33 passed 225 plus 4 conditional skips. Native gates are
still mandatory. No production navigation/version/publication was enabled.

### Native exit and canvas performance checkpoint

The signed private workspace now handles macOS Cmd+Q through a route-owned
AppLifecycleListener. Native-exit-ui-proof-01 verified cancellation before and
after drawing, preservation of the same annotation/source, and route-back discard
with resource release. The lifecycle listener is disposed by its widget; file,
document and exporter owners remain borrowed. This is private-route qualification,
not proof of composition with the existing drawing editor's exit listener.

Exit decisions read current owners at the intent boundary rather than retaining
a clean-document decision in PopScope. Busy export/file/save work blocks both
clean and dirty exits, including work started while an unsaved modal was open.
Tests cover cancellation, repeated requests, disposed listeners, failed/cancelled
save, newer edits during save and busy changes without a widget rebuild.
Native-exit-tests-06 passed eight tests. The earlier clean-route test stalled
because its FileAccess Completers were created in the widget fake-async zone;
creating that test dependency in runAsync fixed the harness. Failed/interrupted
logs remain retained; no production persistence rule was weakened.

Native controller-driven canvas measurements used the same 100-element,
256-segment artwork at 1080p and 4K. At 1080p translated draft frame total-span
p95 was 4.081 ms, maximum 13.373 ms; at 4K p95 was 4.007 ms, maximum 10.359 ms.
Dispatch p95 was 48 and 28 microseconds respectively. These are five-second
controller windows, not physical pointer-to-visible measurements or full-duration
soak tests. Both maxima exceed the 8.33 ms budget of a 120 Hz display. The 1080p
empty baseline also contained a 27.620 ms outlier. No zero-lag claim is justified.
The probe now records counts above both 8.33 and 16.67 ms; existing old reports
cannot retroactively provide the missing 120 Hz outlier count.

Analyze-124 passed and default-release-37 built lib/main.dart (191.2 MB).
Foundation-34 passed 227 tests with four conditional native skips, before the
final clean-route regression was added. Full-suite-10 remains an intermediate run
started before later source edits. Final current-source suite/native/release gates,
portable UI, production helper packaging, native continuous texture/hand parity,
listening, saved-library/export and larger soak qualification remain open.

Current focused rerun: foundation-35 passed 228 tests with four conditional native
skips; analyze-125 passed (8.9 seconds). The native toolbar screenshot comparison
found zero changed pixels in stationary source rows across select/line switches.
The header differs because of a visible hover tooltip, not source movement; the
comparison is recorded in toolbar-viewport-verification.json. This bounded pair
does not establish continuous texture alignment or all accessibility layouts.

### Raw 120 Hz measurement follow-up

Performance-build-08 includes raw frame total-span samples and counts above
8.33/16.67 ms. Native-performance-drag-1080p-02 recorded one translated-draft
frame above 8.33 ms among 601 (p95 4.024 ms, max 11.249 ms). The 4K paired
run recorded one among 600 (p95 4.079 ms, max 9.853 ms). Neither translated
window exceeded 16.67 ms. Compiled plans and document revision stayed unchanged.
The first empty 1080p baseline had a 40.364 ms outlier and remains reported.
Full-suite-10 was active concurrently: these results characterize under-load
engine timings, not an isolated before/after comparison or physical input/display
latency. Both reports and their raw samples remain available. Final acceptance
still needs isolated repetitions, outlier attribution, longer memory workloads
and the actual native pointer workflow. Default-main build is restored afterward;
the user's separate Desktop application was untouched.

Full-suite-10 completed: 1,938 passed, eight conditional skips, no failures, 39m46s. This intermediate run started before later exit/source edits; current focused tests and default Release are recorded separately. It does not close unperformed native/manual or feature gates.

### Identical-pointer no-op checkpoint

Repeated pointer coordinates formerly emitted a new VideoCanvasMoveState even
when inverse-tracked geometry was unchanged. The controller now returns before
geometry editing/state creation for an identical anchored offset. State-identity,
actual pointer, texture identity and Undo contracts passed seven focused tests
(canvas-move-noop-06); no drawing/history or renderer policy changed.

Sequential private Release pairs after the full suite: 1080p-03 to1080p-04,
4k-04 to4k-05. Stationary dispatch p95 changed from33 to5 microseconds and
from27 to5 microseconds respectively. Translated frame p95 remained around
4.1ms. Both post-change translated windows retained one frame above8.33ms;
the4K stationary sample also contained an8.496ms outlier. Single pairs and
native/GPU variance cannot establish a general speedup or zero-lag claim.
Raw samples are retained. The4k-03 run overlapped build09/analyze127 and is
excluded from isolated paired evidence; it was not deleted.

Current no-op checkpoint: foundation-36 passed228 tests with four conditional native skips; analyze-127 passed8.1s; default-release-39 restored current lib/main.dart and built191.2MB. Full feature remains private/incomplete; no publication occurred.

## Pointer follow-up export 06

The final native-picked writing_pencil.wav uses drawingOnly=true independently
of the narration lane. Actual H264/AAC export is 3172x2160 and 15.137333 seconds;
its 0.1–0.85-second drawing window has RMS 0.007605, while 1.15–1.85 seconds
decodes to exact silence before narration starts at two seconds. Fine pen is
visible with its tip on the active underline at 0.5 seconds. Save/reopen and a
1.20-second native seek display the completed underline. The custom PNG trial
was not visible inside this constrained content viewport; calibration/scale
remains unqualified. Its failed trial is retained, not replaced by this built-in
hand result. Production existing-target review entry is also outstanding: the
factory/component tests exist, but workspace track currently opens new targets.


## Saved-target review and imported-hand alignment checkpoint (2026-10-13)

This checkpoint supersedes the outstanding production review-entry and custom
PNG calibration statements in the earlier proof-06 section. The workspace now
opens saved targets through the same review/factory, draft validation and document
commit path. Pointer correction and half-open [0, 2s) reanalysis changed 60 samples;
all later samples, target identity, annotations, audio and settings were retained.
One native Undo restored the exact original envelope; Redo/save/reopen retained
the correction (main-workspace-ui-proof-07/validation.json).

Optional custom-hand placement is a validated immutable value composed into
ProjectSettings. Legacy defaults preserve top-left placement and scale exactly;
new PNG imports reset calibration, existing assets retain it. Pure placement
calculation is shared by the existing preview/export renderer. The settings Cubit
borrows document history; nested alignment only edits its temporary draft and
Cancel restores its previous calibration. The outer Apply is the single commit.
PNG bytes are prepared asynchronously once per image and stale preparation is
rejected. Image bytes and geometry are not decoded/recreated during paint.

The actual native UI imported the technical-pen PNG, selected its nib in image
coordinates and set its size to 33%. Apply/Undo/Redo, save/reopen and active/rest
seeks passed on an independent user-source document. Native H264/AAC export shows
the nib touching the active underline; the completed line remains while the hand
is absent. Decoded drawing audio RMS is 0.005378 in 0.1–0.85s and exactly zero in
1.15–1.85s before narration begins. These are numerical/visual checks, not a
subjective listening verdict (main-workspace-ui-proof-09/validation.json).

A matched draft-preparation microbenchmark on the same 1.8MB imported PNG replaces
per-slider JSON serialization/comparison with comparison of draft-owned fields.
Median/p95 baseline is 14,083/15,222 microseconds; new p95 is 1 microsecond at the
Stopwatch resolution. It measures preparation only, not frame-time, physical
input latency, RSS or a claim of zero latency. Reproduce with
`flutter test --no-pub tool/video_annotation/hand_settings_benchmark_test.dart`.
Existing 1080p/4K raw frame/RSS reports remain separately qualified.

Natural Chrome scroll and browser zoom on unmodified Dart documentation was
captured as 24 discrete screenshots encoded at 4fps. The dependencies field was
valid in all 24, maximum independently localized center error 0.569px, with six
representative reference frames visually reviewed. A heading leaving the viewport
remains lost on return rather than jumping to another heading; manual correction
is required. This bounded worker experiment does not establish arbitrary natural
continuous-recording accuracy (natural-doc-scroll-01/validation.json). Earlier
continuous controlled production preview/export proof remains separately recorded.

Final checks: analyze-151 reports no issues; foundation-48 passes 264 tests with
five conditional native skips; native-tests-11 passes seven actual native checks;
full-suite-18 passes 1,973 tests with nine conditional skips using
NATIVE_EXPORT_TEST=true; production main-build-50 passes macOS Release.
Local catalog is 0.8.148+213, synchronized, unpublished. Expanded nested-modal
regression passes in RTL/LTR after correcting ambiguous test finders and pumping
between separate input events; failed attempts are retained with explanations.

Feature acceptance remains pending the explicitly listed native qualification
items in artifacts/video-annotation/VALIDATION.json: subjective/native-output audio
listening, wider natural continuous tracking, native busy analysis/save interruption,
larger portable copies and physical input-to-display latency. A raced short-source
Cancel-analysis attempt is not counted as interruption evidence. No Push or public
Release was performed. Original source media and the user's Desktop app were
preserved; the private UI clone is separate.


### Local bundle verification

Raw incremental main-build-51/52 succeeds, but strict parent verification reports
an old nested App.framework CDHash despite a valid framework signature. Touching
the app executable and rebuilding did not resolve it; these failed checks remain
recorded. The local candidate was finalized by signing only the outer app with
its existing Release entitlements and ad-hoc identity, preserving the separately
signed inherited sandbox helpers. Strict/deep verification then passed. This
local review artifact is neither notarized nor an authorized stable release.
A future clean release must validate the final bundle after embedding/signing;
build success alone is insufficient.
