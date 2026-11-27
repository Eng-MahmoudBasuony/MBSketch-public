# Implementation and verification status

Current backlog: [REMAINING_PARITY.md](REMAINING_PARITY.md). Entries below are historical and may be superseded.

Reference: `/Users/example/Downloads/OpenDoodler-main`, inventoried in `reference_manifest.json`.

## Implemented

- Independent six-platform Flutter scaffold: macOS, Windows, Linux, Android, iOS, web.
- Original SVG shapes/graphics and four hand PNGs; custom SVG, font, hand and audio import.
- Actual vector glyph outlines, SVG contour drawing, path-length timing, hand tracking, fade/pop entrances, camera easing, crossfade/wipe transitions, final export hold.
- Shared renderer and scene plans for canvas/preview/export; 30 fps export, per-scene midpoint-to-even frame rounding and half-second terminal hold.
- Selection, movement, resize, alignment, snapping, layers, lock/hide, grouping, clipboard inside app, undo/redo, scene duplication/reordering, template persistence.
- New/open/save, autosave/recovery, recent projects, unsaved-close protection.
- Music/voiceover import, trim/volume controls, preview and export mixing.
- Native streaming MP4 through bundled FFmpegKit; local browser WebAssembly MP4; lossless PNG sequence ZIP.
- Responsive panels and light/dark/system themes.

## Known gaps: full replica is NOT complete

- No Windows reference executable output has been captured on this machine. No measured pixel parity or performance parity is established.
- WPF and Flutter use different curve flattening, font rasterization, path bounds and stroke semantics. Current tests validate translated formulas and deterministic output, not identical reference pixels.
- UI is functionally based on the original; exact original layout, all menus and full library management remain incomplete. Audio waveforms have since been implemented; see 0.1.4 below.
- Default placement and built-in template data now follow the source; exact font metrics and some selection interactions still differ.
- SVG masks/clips and embedded SVG text/images can display in settled artwork but are not fully represented in animated contours. Warnings are exposed by the engine.
- Native Arabic shaping uses HarfBuzz FFI and Web shaping uses local HarfBuzz WebAssembly (0.7.34); WPF pixel/font-metric equivalence remains outstanding. The bundled font is a portable fallback; original system fonts require import. Rich-text FormatRuns round-trip and render; imported custom font families still need matching weight/style faces for exact contours.
- Original project JSON retains source metadata and resolves available linked audio/hand files. Custom Flutter fields embed assets, which the original WPF app does not read. Arbitrary originals and bidirectional media portability have not been validated losslessly.
- Source preview and source export differ during transitions; current Flutter transition snapshot behavior needs a reference comparison.
- Browser memory guard limits long exports. Cancellation now reaches native finalization and the browser worker; browser runtime cancellation and native finalization timing still need dedicated UI validation.
- Audio trim/loop parity and real-device audio synchronization need further validation.
- Windows/Linux execution, iOS signing/device execution, and Android device execution are unverified. Generating platform folders does not prove platform support.
- Arabic/English localization and RTL are implemented (0.3.0); a complete accessibility audit remains outstanding.

## Recorded validation (2026-09-10)

- `flutter analyze`: no issues.
- `flutter test --dart-define=NATIVE_EXPORT_TEST=true`: 26 passed.
- CLI export integration: generated 1920x1080 H.264 at 30 fps, 45 frames / 1.5 seconds for a one-second scene plus hold.
- macOS Release: built with bundled FFmpegKit, sandbox enabled.
- Web Release: built with local wasm encoder assets.

Build logs and test artifacts are in ignored `artifacts/`. These checks establish the stated behavior only, not full-source equivalence.
- Native bundled-encoder GUI export verified separately: saved MP4, ffprobe confirmed 1920x1080 H.264, 30 fps, 45 frames / 1.5 seconds; a decoded frame was inspected.
- Browser encoder smoke verified through a clickable local page and video metadata: 320x180, 1 second, playable MP4. This is encoder verification; Flutter browser download persistence is not yet verified.
- iOS Release without codesigning: built successfully; not installed on a device.
- Android debug APK: built successfully. FFmpegKit emits a future Kotlin Gradle Plugin compatibility warning; no global SDK/toolchain changes were made to suppress it.

## Continuation changes

- Added `.obap` file opening/saving, original trailing add-scene sentinel and scene indices. Unknown source metadata is retained through edits rather than silently dropped; native linked audio/hand files can be embedded from their original path or beside the selected project. Missing files are reported for relinking.
- Added per-range bold/italic/underline/strikethrough in the text editor, vector rendering, and JSON, with UTF-16 range rebasing during text edits. Complex script shaping and exact WPF fonts remain outstanding.
- Ported all four built-in template coordinates, default 100x100 bounds, font sizes and delays directly from BuiltInSceneTemplates.cs. New graphics start at (0,0).
- Added the original timeline width/tick calculations, ruler, camera ranges, voiceover/music tracks, transition markers, and drag-to-reorder scenes. Waveform rendering remains outstanding.
- Browser project save now handles file_picker's documented null return after initiating a download; this is not confirmation that a browser retained the file.

### Continuation validation

- 35 tests passed with `NATIVE_EXPORT_TEST=true`; analyzer and `git diff --check` clean.
- Updated macOS Release, Web Release, Android debug APK and unsigned iOS Release all built successfully.
- Native UI: original-style .obap opened; rich text, camera block and transition marker inspected. Selected-word strikethrough was applied through the text dialog and appeared on canvas. Visual review also caught and fixed italic slant direction and preserving resized text bounds during formatting edits.
- Before restarting the editor, its pre-existing open project was saved separately to `/Users/example/OpenDoodler-before-update-20260910.opendoodler`.
- Final native GUI export: formatted text produced a verified 1920x1080 H.264 MP4, 30 fps, 64 frames (1-second scene, 0.6-second transition, one empty-scene frame, and 15 hold frames). Decoded frame inspected: bold, right-leaning italic, underline and selected-word strikethrough were present. Artifact: artifacts/rich-text-native-export.mp4.

## SVG and cancellation continuation (0.1.2)

- Supported SVGs now fit painted bounds, using analytic cubic extrema and affine ellipse bounds; original SVG content stays unchanged. Bounds are computed during cached artwork loading, without raster cropping.
- Added inherited presentation properties, simple CSS specificity/important handling, visibility, nested SVG viewports and symbol/use transforms. Unsupported clipping, masks, filters, complex CSS, percentage geometry and uncertain stroke bounds retain viewport framing with warnings. This does not establish WPF pixel parity.
- Cancellation propagates through encoder finalization; the native pipe drains before cancelling its consumer. CLI regression verifies early cancellation and staging cleanup. Native GUI cancellation during frame production returned to the editor successfully.
- Timeline thumbnails retain project aspect ratio in long scenes. Export progress UI updates are throttled to reduce redundant rebuilds; no measured performance equivalence is claimed.
- Validation: 46 tests passed with `NATIVE_EXPORT_TEST=true`; analyzer clean. Final macOS Release, Web Release, Android debug and unsigned iOS Release builds succeeded.
- Native SVG GUI export verified as H.264, 1920x1080, 30 fps, 1815 frames / 60.5 seconds. A decoded frame was inspected for the padded rectangle and original ellipse. Artifacts: `artifacts/svg-native-export.mp4` and `artifacts/svg-native-frame.png`.

## MBSketch identity (0.1.3)

Application renamed to MBSketch, Dart package `mbsketch`, organization namespace `com.mbsketch`, application identifier `com.mbsketch.app`. No public domain registration is performed. Existing project file formats and storage keys are retained; the new application identifier uses separate OS app storage. Analyzer, 46 tests and diff whitespace checks passed. macOS Release, Web Release, Android debug and unsigned iOS Release built successfully; Windows/Linux execution remains unverified. Source directory renamed to `/Users/example/StudioProjects/MBSketch`.

## Branding, audio and architecture continuation (0.1.4)

- Generated the requested MB/pen blue-gold logo and stored the original output in `assets/branding/mbsketch-logo.png`. A reusable BrandLogo widget displays it on the launch screen. This is a raster brand asset, not a vector master or a finished set of platform launcher icons.
- AudioRegion centralizes trim/source-time calculations and generates the same FFmpeg audio filters for native and browser exports. Trimmed music now loops after trimming; voiceover starts follow rounded export frame boundaries. CLI audio regression verifies repeated non-silent samples beyond the first trim interval. Real-device playback timing is still unverified.
- Waveform decoding and display added with WaveformCubit/copyWith, immutable peak data, 12-entry cache and stale-result guards. Native decoder integration verified with a real WAV. Browser waveform and audio-filter runtime validation remains outstanding.
- LibraryRepository and LibraryCubit serialize mutations and commit state only after successful persistence. Tests cover rapid edits, failed storage, immutable lists and independent template identities. Saved templates can be deleted from the library; full source library UI parity remains open.
- 53 tests passed with NATIVE_EXPORT_TEST=true; analyzer clean. Renderer benchmark recorded 10/100/300-graphic fixtures in artifacts/render-benchmark-014.json, using Flutter test rasterization at 1080p. These timings are not Release measurements or WPF performance comparisons.
- The major WPF curve/closed-path, advanced SVG, font shaping and reference-platform gaps listed above remain open. No Windows WPF runtime or physical Android/iOS device was available for comparative execution in this session. Full carbon-copy completion is not claimed.

- Final native waveform decoding streams full-band PCM into peak buckets, avoiding full decoded-audio allocation and preserving high-frequency signals; a 10 kHz WAV regression passed.
- User project backed up before UI review to `/Users/example/MBSketch-before-014-20260910.obap`. Native UI review could not finish because the Mac was locked; no visual verification of 0.1.4 is claimed.

## Export frame-state continuation (0.1.6)

Compared `ExportRenderHandler.RunSceneAsync` and `RunTransitionAsync` directly with the Flutter implementation. WPF retains the outgoing canvas at its last sampled time while adding the transition overlay; Flutter previously repainted at the mathematical scene end and hid the hand. ExportSample now carries explicit scene/local-time and transition state, and the renderer retains the last sampled scene/hand/camera while applying the overlay in the outgoing camera space. Preview behavior is unchanged. MP4 and PNG sequences share this path.

Explicit scene indices also fix zero-duration scenes whose identical global timestamps previously resolved to a later scene. Regression tests compare raw frame pixels across the transition boundary and verify distinct colors for two zero-duration scenes. All 55 tests pass, including native encoder integration; analyzer is clean. These source-based checks do not establish full WPF pixel parity or validate all transition edge cases.

## Explicit SVG segment timing (0.1.7)

Source inspection: SceneTimelineEngine.GetTotalLength sums LineSegment/PolyLineSegment points but does not add PathFigure.IsClosed's implicit closing edge. SVG `path` timing now measures explicit segments separately from complete PathMetric geometry; hand tracking still follows the complete contour. An explicit line back to the start remains counted. Affine transforms and contour order are preserved. Unsupported/mismatched contour counts retain prior metric timing; primitive shapes and text still use existing timing and need separate source validation. Curve lengths still use Flutter approximation, not a port of WPF flattening.

59 tests passed, including a raw-pixel stroke-reveal regression, closed-versus-explicit closing segments, affine transformation, immutable timing lists and the native export integration. Analyzer clean. No WPF runtime pixel-parity claim is made.

## Pop-in placement continuation (0.1.8)

The source applies RenderTransformOrigin=(0.5,0.5) to the image element after fitting its DrawingImage. The Flutter renderer previously used the requested graphic width/height as the pivot even when contain-fitting produced a smaller painted rectangle. ArtworkPlacement now centralizes uniform scale, painted dimensions and center; the renderer uses this same center for Pop In. Tests measure red-pixel bounds during animation and after settling for tall and wide SVGs in oversized graphic boxes. All 62 tests passed and analyzer was clean. Text/WPF font layout parity remains a separate unresolved issue.

## SVG stroke clipping continuation (0.1.9)

Basic userSpaceOnUse clip paths composed of path/rect/circle/ellipse/polygon/polyline/line/group geometry now clip animated strokes. Nested group clips intersect in transformed document coordinates. Complete path metrics and timing remain intact, so no new artificial cut edges are drawn and the hand continues along the original path. Existing viewport framing is retained; clipping does not enable tight-bound normalization yet. Clip definitions involving objectBoundingBox, percentages, use/text/images, class/style-driven clip content, masks or filters remain unsupported and warned. This is bounded SVG support, not proof of WPF reference equivalence.

65 tests passed, including raw-pixel clipping, nested transformed intersections and explicit unsupported-unit warnings; analyzer clean. No native visual review or WPF runtime comparison was performed for this change.

## Relative SVG clipping continuation (0.1.10)

Basic objectBoundingBox clips now resolve against unclipped geometric target bounds, excluding stroke expansion. Group bounds include child transforms; the target transform is applied once after mapping normalized clip coordinates. The shared renderer retains the full contour for stroke timing and hand tracking. Referenced/text/image targets, style/class-dependent bounds and percentage geometry remain unsupported and warned.

67 tests passed with NATIVE_EXPORT_TEST=true; analyzer clean. New tests verify offset target bounds, stroke exclusion and nested child transforms. Existing raw-pixel clip tests remain passing. This does not establish WPF equivalence, advanced SVG coverage or completion of the full port.

0.1.10 build verification: macOS Release, Web Release, Android debug APK and unsigned iOS Release all succeeded. These are compilation checks; Windows/Linux and physical-device execution remain unverified. `git diff --check` passed.

## Referenced SVG clipping continuation (0.1.11)

Clip paths now support local `use` references that directly target path/rect/circle/ellipse/polygon/polyline/line geometry. Both href and xlink:href are accepted. Target, use, x/y and referenced-shape transforms compose without changing full contour metrics or animation timing. Indirect/cyclic/external references and unsupported styled or percentage geometry remain warned.

Clip silhouettes ignore fill, stroke and opacity; clip-rule determines holes, with display/visibility still respected. This follows SVG 1.1 clipping semantics (https://www.w3.org/TR/SVG11/masking.html#EstablishingANewClippingPath). It is not evidence of exact WPF behavior.

71 tests passed with NATIVE_EXPORT_TEST=true; analyzer and diff whitespace checks passed. New coverage includes transform order, xlink references, evenodd holes, rejection of cyclic/external references and animated raw-pixel clipping with unchanged contour timing. Full complex SVG, Arabic shaping, interface and reference-runtime gaps remain open.

0.1.11 builds succeeded: macOS Release, Web Release, Android debug APK and unsigned iOS Release. No Windows/Linux or physical-device execution, native UI review, or WPF reference comparison was performed in this continuation.

## Nested SVG viewport continuation (0.1.12)

Nested svg and symbol stroke geometry now clips to explicit numeric viewport dimensions before applying viewBox scaling/alignment. Hidden/scroll overflow intersects with ancestor clips; visible/auto leaves the ancestor clip intact. Overflow is not implicitly inherited. Zero-size viewports contribute no contours. Complete contours and timing are retained for visible viewports, so clipping does not add artificial stroke edges or shorten hand motion.

Implicit/relative viewport dimensions remain unresolved and warned, as do advanced clip/mask/filter features. Existing viewport framing is retained pending reference validation. This follows the viewport/overflow distinction in SVG 1.1 (https://www.w3.org/TR/SVG11/masking.html#OverflowProperty), not verified WPF pixel equivalence.

75 tests passed with NATIVE_EXPORT_TEST=true; analyzer and diff whitespace checks passed. Added geometry tests for viewBox letterboxing, inherited intersections, symbol use, zero dimensions and a raw-pixel animation regression. Arabic shaping, full interface parity and cross-platform/reference execution remain unfinished.

0.1.12 builds succeeded: macOS Release, Web Release, Android debug APK and unsigned iOS Release. Physical devices, Windows/Linux, native UI review and WPF reference execution were not validated in this continuation.

## Export narration continuation (0.1.13)

Source inspection in ExportRenderHandler.cs (rawVoiceoverCues processing) establishes that exported narration is capped at the next scene's content start, including the transition, while the final voice is not capped at scene end. PreviewPlaybackHandler.cs stops narration during transitions. The Flutter audio resolver now preserves this export/preview distinction, allowing final exported voice through the 15-frame hold and respecting explicit source trim limits.

Export scene/transition frame-count helpers are shared by sample generation and audio scheduling. Audio duration no longer constructs an entire ExportSample list. Flutter scheduling remains bound to actual rounded frame counts; exact WPF floating-clock equivalence remains unverified.

79 tests passed with NATIVE_EXPORT_TEST=true; analyzer and diff whitespace checks passed. Tests cover rounded boundaries, zero-duration scenes, preview separation, explicit trim limits, and a real FFmpeg mix whose samples verify voice continuation through transition/hold with no overlap at the next voice boundary. Device audio timing and WPF runtime comparisons remain unverified.

0.1.13 builds succeeded: macOS Release, Web Release, Android debug APK and unsigned iOS Release. Native UI/device execution and WPF runtime parity remain unverified.

## Preview audio continuation (0.1.14)

An unplayable music trim previously returned from AudioPlayback.seek before narration setup. Music is now skipped independently so valid narration can start. Narration uses AudioRegion source-time rules, treating invalid trimEnd consistently with export, and stops at the earlier of scene duration, valid trim end and natural source end. Empty plans are handled without scene indexing. Source-loading completion checks playback generation before proceeding after pause.

AudioPlayback accepts a player factory so transport behavior can be tested without platform audio or new dependencies. Five transport regressions cover invalid music, invalid narration trim, natural/scene boundaries, pause during loading and empty plans. All 84 tests passed with NATIVE_EXPORT_TEST=true; analyzer and whitespace checks passed. These controlled-player tests do not prove device latency, arbitrary seek-race safety or actual speaker output. Full replica gaps remain open.

0.1.14 builds succeeded: macOS Release, Web Release, Android debug APK and unsigned iOS Release. Native UI review, physical-device audio and WPF runtime comparisons remain unverified.

## Library management continuation (0.1.15)

Saved graphics and templates expose explicit Rename/Delete popup actions through a shared LibraryItemMenu. Graphic long press no longer deletes content. Renaming validates nonempty trimmed names and persists through existing LibraryCubit serialization; scene/template contents remain unchanged. Library search now includes built-in and saved template names. Menu path: Library > Graphics or Templates > item menu > Rename/Delete.

New widget tests exercise validation (including Arabic names), cancellation and explicit deletion. A Cubit test checks both rename operations survive reload without changing embedded graphics. Analyzer clean. The first full run timed out in native export during a long wall-clock interruption; the isolated export recheck passed, then all 88 tests passed on a complete rerun with NATIVE_EXPORT_TEST=true. The timeout cause was not established. Native UI visual review and full interface/reference parity remain outstanding.

0.1.15 builds succeeded: macOS Release, Web Release, Android debug APK and unsigned iOS Release. Diff whitespace check passed. No physical-device or WPF runtime validation was performed.

## Project backgrounds and alpha export (0.2.0)

Added an immutable, persisted background enum and solid color setting without replacing legacy BoardType. Old files and default settings retain legacy board colors. A shared vector background painter implements ten Inkplainer-derived presets; patterns use an isotropic 720-unit design height for consistent output. Settings show visual swatches and an explanation of transparent export. Checkerboard is presentation-only. Transparent transitions erase via an isolated destination-out layer; legacy transition paint remains unchanged.

Native MOV output uses ProRes 4444 with 16-bit codec alpha, straight 8-bit RGBA source pixels, Rec.709 conversion/tagging and PCM audio. This preserves the renderer's source alpha without claiming increased source color/alpha precision. MP4 is explicitly unavailable for transparent settings; PNG ZIP remains available. Native encoder cancellation/staging cleanup is shared with existing MP4.

94 tests passed before native UI review, including real ProRes decoding, source alpha/color preservation, PNG transparency, default migration and existing MP4 tests. Bundled macOS FFmpegKit separately encoded and decoded alpha successfully. Settings swatches were visually reviewed on macOS and cancelled without applying to the user's project. Final Cut compositing and physical mobile devices remain unverified. See BACKGROUNDS_AND_ALPHA.md for usage and verification scope.

Final 0.2.0 verification after UI polish: all 94 tests passed; analyzer and diff whitespace checks passed. macOS Release, Web Release, Android debug APK and unsigned iOS Release built successfully. Background setting changes were cancelled during native UI review; recovery data was backed up before opening it.


## Relative nested SVG viewports (0.7.0)

Resumed the renderer port after the UI/branding continuations. Source inspection confirms GeometryHelper delegates SVG decoding to SharpVectors/WPF while SceneTimelineEngine flattens and samples the resulting paths. The Flutter contour parser now carries the containing viewport through nested groups and local use references, resolves percentage x/y/width/height, defaults omitted nested dimensions to the containing viewport, and accepts px. The viewport clipping rectangle remains before viewBox scaling. Full path metrics and hand timing remain intact.

Tests cover relative versus explicit geometry, default/px dimensions, viewBox letterboxing, symbol use, zero percentage dimensions, and identical animated RGBA output for equivalent relative/absolute SVG fixtures. This is deterministic Flutter fixture equivalence, not a WPF runtime pixel comparison. Reference semantics: https://www.w3.org/TR/SVG11/coords.html#Units.

Remaining renderer gaps: masks/filters, SVG text/images as animated paths, font-relative and physical lengths, percentage shape geometry outside nested viewport/use attributes, advanced styled/referenced clipping, and WPF flattening/rasterization parity. Existing viewport-framing warnings remain conservative. Full source parity and performance parity are still unverified.

## Relative clip geometry (0.7.2)

Vector clip primitives and directly referenced shapes now resolve percentage and px lengths before clip/target transforms. User-space clips use the containing viewport; objectBoundingBox clips use unit coordinates then the existing object-bounds transform. Circle radii use the normalized diagonal. Path metrics remain untrimmed. Focused tests cover rectangle and use equivalence, object-relative clipping and circle radius. Masks, filters, styled clips and text/image animation are still not completed; this does not establish WPF output parity.

## Source-derived stroke reveal (0.7.4)

Source: OpenDoodler `Utils/SceneTimelineEngine.cs` BuildScenePlan / ApplyGraphicState uses a single-entry StrokeDashArray with explicit timing length and StrokeDashOffset = length * (1 - fraction). WPF dash lengths are multiples of pen thickness (https://learn.microsoft.com/en-us/dotnet/api/system.windows.shapes.shape.strokedasharray). The former Flutter prefix extraction represented only the first dash. Active thin-pen strokes now repeat the dash/gap pattern over the full metric, including closing geometry, while retaining the separate timing length and hand tracking. Animated stroke miter limit is explicitly 10.

Correction to the earlier parity backlog: GeometryHelper.ConvertToGeometry copies GeometryDrawing geometry and nested DrawingGroup transforms, but does not copy clip geometries/opacity masks or ImageDrawing content into the animated geometry. Full SVG masks/filters/image animation therefore cannot be assumed to be original behavior. The settled DrawingImage follows a separate rendering path. Existing enhanced Flutter clipping remains enabled; it is not proof of original parity.

Known differences still requiring Windows reference capture: pre-start/zero-progress dash behavior, flattening tolerance, rasterization, transformed bounds, settled SVG capabilities and text font metrics. These tests validate source-derived interval calculations and Flutter output; no original WPF runtime comparison has been performed.

## Compiled camera timeline (0.7.6)

SceneTimelineEngine.BuildScenePlan uses OrderBy(StartTime), preserving source order for ties. CameraTimeline now explicitly breaks equal-start ties by source index and prepares an immutable ordered list once in ScenePlan. Both renderer camera paths use it. Binary lookup replaces per-frame list copying/sorting and linear scanning; endpoint transform/easing calculations are unchanged. Tests compare 241 frame times against last-started traversal through overlapping moves and gaps, plus 80 simultaneous starts. This removes repeated sorting; no wall-clock performance multiplier or WPF pixel equivalence is claimed.

## Independently executed camera reference

The original, unmodified CameraTransformMath.cs was compiled and executed with a repository-local .NET 8 SDK. The C# generator produced 640 committed reference cases across viewport shapes, zooms, easing modes and clamped fractions. The Flutter regression test validates scale/translation against those results with 1e-9 absolute tolerance and checks source SHA-256 provenance. See tool/reference_camera/README.md. This is a numeric source comparison, not original WPF frame capture. No application behavior or release version was changed for this verification-only work.

## Export frame rounding reference

Added 360 independently generated .NET rounding cases around half-frame duration boundaries. The generator executes the Math.Max(1, (int)Math.Round(duration * 30)) formula used by ExportRenderHandler's scene and transition loops; the full WPF handler is not run on macOS. Flutter tests check scene and transition counts, total count with the 15-frame end hold, final sampled local time and hidden hand during the hold. This verifies numeric sampling rules, not encoded original-video pixel/audio comparison. Verification-only work: application version unchanged.

## Original audio trim comparison

The reference generator now compiles the unmodified ExportProgressMath.cs and calls BuildTrimArgs for 16 trim inputs (zero/full-track, equal/reversed endpoints, fractional starts and explicit ends). A real FFmpeg test decodes both the original input-option path and MBSketch's filter path to 48 kHz mono float PCM and compares every output byte. All tested non-looped, single-track trim outputs matched. This does not establish whole soundtrack parity.

A remaining source difference was identified in VideoExporter.cs's multi-track branch: original amix omits normalize (FFmpeg default normalization) and sets dropout_transition=0; MBSketch explicitly uses normalize=0. Multi-track levels therefore require a separate parity decision/test. Existing audio levels were not changed in this verification task. Original stream_loop behavior also needs its own reference comparison; the trim test does not validate repeated source playback.

## Original export mixing (0.7.10)

Resolved the previously documented normalization difference: audioMixFilter now explicitly uses amix duration=longest, dropout_transition=0 and normalize=1, matching VideoExporter's multi-track branch. Preview playback remains unchanged, following the source's separate preview behavior. Existing clip volume settings remain applied. This is an audible change for multiple tracks: levels may be lower than the previous additive mix, including while a delayed narration input contains silence.

The real FFmpeg reference test compares 144,000 decoded float samples against a filter built from the original music-volume/delayed-voice/amix sequence, with tolerance 1e-6. Checks include silence before narration, overlapping music/voice and the immediate level change after narration ends. The existing scene-boundary audio expectation is updated to the reference-normalized value. This proves the tested mix configuration, not every codec, loop case or WPF video frame.

### 0.7.12 — SVG import bounds and diagnostics

Undashed, non-degenerate SVG `line` strokes now use affine bounds for butt,
round and square caps. Animated paths and clips use the painted crop origin,
matching the settled picture. Import diagnostics are summarized in the active
UI language. General paths, polygon joins and dashed lines still retain the
original viewport; this is not full stroked-path bounds parity. Regression
coverage checks cap bounds, cropped picture/path alignment and notice grouping.
Full default suite: 149 passed, 9 skipped; analyzer clean. No user-supplied SVG
file was available for a visual comparison of the reported example.

## Export voice delay (0.7.13)

VideoExporter.cs line 282 uses Math.Max(0, (int)Math.Round(StartSeconds * 1000))
followed by FFmpeg adelay in milliseconds. AudioRegion previously rounded to
48 kHz samples. Export now uses the same nonnegative midpoint-to-even
millisecond delay. At 1/30 s this means 33 ms instead of 1600 samples; at 2/30 s,
67 ms. Preview sourceTime remains unchanged. Tests cover half-millisecond ties
and compare decoded PCM against the original delay filter at both fractional
frame starts. All 160 tests passed with NATIVE_EXPORT_TEST=true; analyzer clean.
This does not validate WPF rendered frames or music loop/trim equivalence.

## Music loop reference investigation

Executed VideoExporter.cs's input `-ss/-t -stream_loop -1 -i` sequence with
FFmpeg 8.0.1, using a one-second 48 kHz float PCM WAV and a three-second output.
Without trim, original and application outputs match byte-for-byte (144,000
samples). With trim 0.25–0.75 s, the original input `-t 0.5` sequence emits only
24,000 samples; MBSketch correctly repeats that interval to 144,000 samples.
Start-only trim also differs in the exploratory run and produced timestamp
warnings; that behavior is not treated as a stable reference contract.

The committed audio_loop_reference_test checks every sample of three application
cases (full source, start-only and bounded trim) against repeated source data,
and captures untrimmed equivalence and bounded-trim divergence with the original
command. Preserve the current trim-before-loop behavior rather than reproduce
premature music termination. This verifies local FFmpeg commands, not the Windows
application's bundled FFmpeg version, encoded AAC or audible playback. No runtime
change or release bump was made for this verification-only continuation.

## Closed stroke joins (0.7.14)

Original GeometryHelper.GenerateMultiplePaths clones each PathFigure, preserving
its closed state. Flutter PathMetric.extractPath returns an open path, losing
the closing join even when a dash covers the full contour. revealStroke now
closes extracted geometry only when the source is closed and the interval spans
its full length. Partial intervals and thin-pen dash runs remain open. Metrics,
timing and hand position are unchanged. Tests cover topology and compare RGBA
pixels against a directly painted closed rectangle using the same miter pen.
Full suite passed 162 tests; an additional pixel regression passed in the focused
six-test suite. Analyzer clean. This is Flutter raster verification, not a WPF
captured-frame comparison. Pre-start thin-dash behavior remains different.

## Pre-start stroke visibility audit

SceneTimelineEngine.ApplyGraphicState assigns unfinished segments opacity 1,
including before their graphic starts, with dash offset equal to timing length
at zero progress. Its comments intend this to hide the geometry. For thin pens,
the dash/gap pattern can repeat within a contour, so that mechanism alone does
not guarantee invisibility. MBSketch intentionally retains explicit pre-start
and zero-progress visibility guards. Do not classify this as unimplemented
intended behavior or remove guards just to reproduce a likely source artifact.

Added a raw-pixel regression with a delayed two-contour SVG and a 0.25-width pen:
no ink before the graphic start or at its zero-progress frame, first contour
visible halfway through its turn while the second stays hidden, and second
visible during its own turn. Focused test passed; analyzer clean. No WPF runtime
capture was performed; the source-side leakage remains a source-derived risk,
not an observed Windows screenshot. Runtime/version unchanged.

## Polygon timing consistency (0.7.16)

SVG polygon/polyline timing now sums explicitly listed transformed edges, like
our equivalent path representation. Polygon's implicit closing edge remains in
hand geometry but is excluded from stroke timing; explicitly repeating the
start point counts that edge. This follows SceneTimelineEngine.GetTotalLength's
explicit-segment policy. A transformed triangle regression checks equivalent
path/polygon timing, full closed geometry and explicit-return handling. This
establishes Flutter representation consistency; SharpVectors' exact generated
PathFigure representation and WPF runtime output still require verification.

## Preview transition camera transform (0.7.17)

PreviewPlaybackHandler.cs keeps the outgoing canvas transform during transitions
(lines 322–326); export already applies that transform to its overlay. Flutter's
preview overlay previously omitted it. Preview now applies the outgoing scene's
resolved camera transform around overlay painting for both wipe and crossfade.
Two pixel comparisons use an identical outgoing scene time and transition
fraction in preview and ExportSample rendering. Export's real last-frame sample
and preview's terminal scene time remain distinct; this does not claim identical
frames at every export/preview wall-clock timestamp or WPF snapshot parity.


## Dedicated library manager (0.7.18)

Added the original dedicated-library concept using the existing LibraryCubit and
repository: search, SVG preview, rename, delete and library-only import. Scene
copies are not mutated. The sidebar folder button opens the manager. Full suite
170 passed; analyzer clean; macOS Release and Web Release built. Native visual
review of this new dialog was not performed. Batch import and invalid-item
scanning remain open in the current backlog.

## Batch library import (0.7.19)

The library manager selects multiple SVG files, validates each sequentially,
retains input order and commits valid graphics in one repository operation.
Unreadable/malformed files are listed separately; artwork warnings identify
files needing preview. Persistence failures leave library state unchanged.
Scene content is not changed. Tests exercise mixed valid/invalid/read-failure
inputs and failed batch persistence followed by recovery. Native multi-file
picker interaction has not yet been manually verified.

## Render-validated library cleanup (0.7.20)

The library manager now exposes Scan and clean. Each saved graphic is loaded
through the shared ArtworkStore and accepted only when it produces finite,
positive artwork dimensions. Invalid entries are collected sequentially and
the valid list is persisted in one atomic library mutation. A storage failure
leaves Cubit and repository state unchanged. The result dialog lists removed
names; graphics already copied into scenes are independent and remain intact.
Focused tests cover valid/malformed/missing artwork, immutable cleanup results,
atomic removal and persistence failure. Native visual review is still pending.

## Storage-level saved-library paging (0.7.34)

Saved graphics now migrate from the legacy all-in-one preferences JSON into a
compact searchable index and individual entries. Migration writes every entry
before publishing the index and retains the legacy value as a recovery source.
The editor and manager read/search in pages of 20; serialized add, rename,
delete and cleanup operations do not discard unloaded entries or scene copies.
Regression tests cover a 55-entry migration, direct third-page reads, indexed
search, rename/delete and Cubit page/reset behavior.

## 0.7.27 — Affine rectangle stroke bounds

Square-corner, undashed SVG rectangles with miter joins now calculate the
transformed outer corners directly. Rotations and shears can therefore use tight
bounds instead of the full source viewport. Rounded corners, other joins, short
miter limits and dashed transformed rectangles retain conservative fallback.
This is analytic SVG geometry coverage, not evidence of pixel parity with WPF.
## 0.7.29 — Completed terminal export frame

The last encoded frame of every scene now resolves at the exact scene duration,
and the terminal half-second hold repeats that completed state. This fixes an
endpoint omission also present in the inspected WPF fixed-30-fps loop, which
captured only through `duration - 1/30`. Frame count and export duration remain
unchanged.

## 0.7.35 — Conservative complex stroke bounds

Undashed paths, polygons and polylines use affine pen-support envelopes plus
outer miter and square-cap extrema. These bounds deliberately remain conservative
(control-point bounds for curves, round envelopes for butt/bevel strokes); they
are not exact painted bounds. Existing line and rectangle calculators remain in
place. Dash patterns, vector effects and zero-area contours retain the prior viewport
fallback, preserving the established thin-pen and terminal-frame fixtures.
Repeated vertices and explicit/implicit closes are handled without changing
original contours, stroke lengths, source SVG or the shared normalization origin.

Source review confirms OpenDoodler's GeometryHelper uses SharpVectors 1.8.5
FileSvgReader, and SceneTimelineEngine / SceneRenderHelpers fit DrawingGroup.Bounds.
This implementation has not been executed against that Windows-only WPF runtime.
Flutter raster containment covers five path fixtures across all three caps and
three joins with affine transformation (45 combinations). This checks absence of
cropped painted pixels, not equality of bounds or WPF rasterization.

## Reference capture and migration interruption verification

Verification only; application remains 0.7.35+63. Added tool/reference_svg with
36 identical-input fixtures, actual Flutter bounds capture, and a SharpVectors
1.8.5 WPF bounds/flattened-geometry capture program. The C# program cross-compiles
with .NET 8 for Windows (zero warnings/errors); the default execution target is
.NET 10 Windows, matching the inspected original project. It has not run on WPF.
Comparison rejects changed input hashes, missing/duplicate cases and invalid
bounds; enclosing bounds are reported separately from matching bounds. Four
Python tests validate these distinctions. No fabricated reference capture is
committed, and no frame/timing equality is inferred from this tool.

Library recovery tests inject failure before each of six item writes and the
index publication, then recreate storage/repository from the saved snapshot.
All seven cases recover complete original entries, preserve legacy JSON and an
unrelated key, and permit subsequent paged reads. This verifies modeled storage
exceptions and restart, not OS durability under physical power loss.

## Actual Windows/WPF SVG capture — 2026-09-11

Supersedes the earlier local-runtime blocker for the SVG harness. Executed on
Windows GitHub Actions with .NET 10.0.12 and SharpVectors 1.8.5.0 in run
34555393516 (commit c30a3b7810921f6a01fb3e2d67317e148cef043d). All 36 cases
were captured; both inputs have matching byte-level SHA-256. Strict comparison
returned 0/36 equal bounds and 10/36 enclosing at 1e-6. A diagnostic 0.01-unit
threshold separates tiny differences from six material shortfalls: curve/miter
(1.5593 units) and repeated-vertex/bevel (1.1095 units), for each cap. These are
bounds differences, not proof of cropped Flutter pixels or WPF frame parity.
Evidence and execution instructions: tool/reference_svg/README.md.

Application behavior was not changed by this experiment. The dedicated test
branch was pushed without merging into the application branch. Initial harness
identity-transform and checkout-newline problems were fixed; the final capture
and artifact upload succeeded, while strict comparison correctly failed.

## 0.7.36 - Actual settled SVG stroke envelope

Windows run 34555993965 records 4x alpha-pixel bounds and actual SharpVectors
pens. The local flutter_svg picture extends below the former curve/miter
envelope (163 versus 146.6921). Pinned vector_graphics_compiler 1.3.0
geometry/matrix.dart scaleStrokeWidth and svg/parser.dart transform paths
first and use mean axis-scaled pen width. Affine-only bounds missed this.

Complex undashed paths now union affine bounds with the transformed
centreline/scalar-pen envelope. Source SVG, contours and timing stay intact.
The actual-SVG raster regression fails before the fix and passes after it
across 36 fixtures (0.5 document-unit coverage allowance at 4x).

WPF exact bounds equality remains 0/36; strict enclosure is 14/36 at 1e-6.
At the separate 0.01-unit diagnostic threshold, the six material shortfalls
reduce to three repeated-vertex/bevel cases, each 0.30588 units. WPF pixels
also differ; this fix does not establish WPF pixel or full-app parity.
Evidence: tool/reference_svg/evidence/windows-34555993965.

### Windows repeated-vertex investigation (2026-09-11, no product version change)

- Actual Windows run 34596923312 captured 108 new cases using the pinned
  SharpVectors/WPF reader; input SHA matches the local Flutter capture.
- Duplicate interior points changed WPF paint/occupied-pixel bounds in 18/54
  pairs (bevel joins), versus 0/54 Flutter pairs. All captured WPF miter limits
  were 1 despite requested SVG values 1/4/10. Source-level cause remains open.
- Added a normal-suite regression for all 108 Flutter captures, checking pixel
  enclosure and pairwise paint bounds, occupied-pixel bounds and timing lengths.
- Retained raw captures, fixture, provenance and a reproducible analysis under
  `tool/reference_svg/evidence/windows-34596923312/`.
- Validation: 208 Flutter tests passed with NATIVE_EXPORT_TEST=true; analyzer
  clean; seven Python comparison tests passed; release sync and diff checks pass.
- This step changes tests/tooling/documentation only. No new product release or
  rendering change; no new Release build. Earlier build results remain historical.
- This isolates a compatibility difference, not complete image/frame parity.
  Windows capture succeeded, while the workflow's existing bounds-equality gate
  correctly stays red because the original 36 cases still differ.

## 0.8.1 - Primitive pixel bounds and measured core differences

Fixed actual settled SVG pixels escaping affine-only line/rectangle/circle/
ellipse bounds under nonuniform transforms. A real SVG capture failed before
this fix; 36 primitive raster cases now pass. Original contours and timing are
unchanged; nine dashed-curve cap/offset combinations retain viewport fallback.

Windows run 34604782506 captured 36 primitive cases: strict bounds equality
9/36, enclosure 27/36 at 1e-6. Capture succeeded; existing workflow equality
gate remains red. No full WPF pixel/frame-parity claim. The SharpVectors 1.8.5
miter rule was traced to its pinned source, and the previous curve fixture's
length differs by about 0.0802%; evidence and exact limitations are documented
in tool/reference_svg/README.md.

Validation: 216 Flutter tests passed (NATIVE_EXPORT_TEST=true), nine Python
comparison tests passed, analyzer clean, macOS Release build succeeded,
release catalog synchronized and git diff --check clean.

## 0.8.4 — Cubic animation subdivision

Implemented WPF HFD subdivision for SVG C/S paths in document coordinates.
The nine captured curve fixtures now reproduce the reference polylines when
stored as Flutter paths; explicit lengths agree within 1e-9. Equal-progress
positions against WPF doubles differ by at most 0.000016 document units across
the 36-case corpus, compared to the prior 0.20264 curve deviation. Evidence:
`tool/reference_svg/evidence/cubic-fix-20260911/`; method and limits:
`docs/SVG_FLATTENING.md`. Arc/quadratic conversion, text/primitive flattening,
exact dash bounds and repeated-bevel WPF paint differences remain open.

Validation: full 220-test suite passed, analyzer clean, macOS Release build
succeeded. Additional relative/smooth/reflected-control regression added after
that run and checked separately. Existing tests were preserved unchanged.

## 0.8.5 — Quadratic SVG reference conversion

Extended subdivision to Q/T and mixed cubic/quadratic paths after an actual
Windows capture of 14 new cases. Eight non-arc cases agree within 0.00003 units
in sampled position; the six arc candidates still differ (max 0.016367 units)
and are not enabled. Original arc fallback and all existing tests remain.
Evidence/provenance: tool/reference_svg/evidence/windows-34611869420.
Full suite 222 passed, 13 Python comparison tests passed, analyzer clean.

## 0.8.6 — SVG arc animation conversion

Added WPF float32 arc-to-cubic conversion followed by shared subdivision.
Six captured Windows arc cases now have maximum sampled position difference
below 0.00004 document units; all 14 curve cases have reference regressions.
Relative commands, smooth-command state after arcs, zero radii and coincident
endpoints are covered. Settled artwork/source SVG remain unchanged. Evidence:
`tool/reference_svg/evidence/arc-fix-20260911`. Exact dash bounds and bevel
painting differences remain open; this is not whole-frame parity.

## 0.8.7 — Dashed primitive cap containment

Fixed an actual raster regression: square dash caps on circles/ellipses escaped
closed-stroke bounds. Enclose affine/scalar pen support without modifying paths,
source SVG or timing. All 36 primitive raster combinations pass after the fix;
`circle-square-0` failed before. Conservative bounds are not exact WPF bounds.

## 0.8.8 — SVG dash phase correction

The pinned SVG compiler parsed dashoffset but did not pass it into its dasher,
and did not restart dash phase on subpaths. A real two-subpath raster regression
failed before the fix. A local licensed copy of compiler 1.3.0 now applies the
phase, handles odd periods and zero intervals, and restarts each subpath.
Root SVG assets and animation contours/timing stay unchanged. Regression tests
cover zero/positive/negative/equivalent-period offsets and equivalent odd/zero
patterns. Patch documentation: third_party/vector_graphics_compiler/MBSKETCH_PATCH.md.
Exact transformed/curved dash bounds and WPF bevel paint remain open.

## 0.8.9 — Arc-length placement of curve dashes

Replaced `t = dashLength / curveLength` with numerical arc-length inversion in
the local SVG compiler's cubic dasher. A collinear but nonuniform cubic failed
raster equivalence with a straight line before the correction and passes after.
Independent 4096-sample integration verifies each full dash on a curved fixture
within 0.001 document units of its requested length. Source SVG and animation
contours/timing are unchanged. Full suite: 229 passed; analyzer clean.
Exact transformed dash bounds and WPF bevel semantics remain unclosed.

## 0.8.10 — Dash transformation order

The old compiler applied affine transforms before computing dash intervals,
leaving lengths/gaps unscaled. The raster regression failed for scale(2).
Dash construction now precedes transformation, preserving SVG-local distances
and phase. Eight exact raster comparisons cover identity/scale/shear/reflection
and offsets 0/5 against independently authored explicit dash segments. Undashed
paint and animation contours/timing are unchanged. Exact enclosing bounds and
WPF bevel pixel equivalence remain open.

## 0.8.11 — Straight dashed-line bounds

Positive numeric dash intervals on SVG line elements now resolve actual visible
interval envelopes, with signed phase, odd periods, butt/round/square caps and
both affine/settled scalar pens. Lines have no fill area, so an unspecified fill
no longer includes the unpainted last gap. Full animation path/timing stays intact.
Twenty-four actual raster cases validate containment; analytic tests validate
known exact identity bounds. Unsupported units, zero intervals and very dense
patterns keep the prior viewport fallback. General curved-path exact bounds and
WPF bevel behavior remain open; the affine/scalar union may be conservative.

## 0.8.12 — Dashed-path envelopes

Supported positive numeric dash patterns now use the same locally split cubic
segments as the patched settled compiler, then compute affine/scalar pen
envelopes. This reduces viewport whitespace while retaining conservative bounds.
Fifty-four actual raster cases cover cap/join/offset/transform combinations.
The previous viewport expectation for supported curves is replaced with shared
bounds/normalization checks, exact timing preservation and sampled translated
path agreement. Zero intervals retain an explicit viewport fallback regression.
Dense/unsupported patterns also remain fallback. Exact WPF bounds/bevel pixels
remain unresolved; no full parity claim. Evidence: dashed-paths-20260911.

0.8.12 verification: full 235-test Flutter suite and 13 Python comparison tests
passed; analyzer clean. The supported-dash viewport expectations were replaced
with resolved-bounds and unchanged geometry/timing checks; unsupported vector
effects and zero-dash fallback remain explicitly tested.

## 0.8.13 — Analytic curve extrema in stroke envelopes

Stroke envelopes now use analytic Bezier extrema when source path data is
available, retaining affine/scalar pen support and cap/join calculations.
A round-cap curve with control y=130 reaches only y=105; expected stroke bottom
is 110, not the old 135. The focused test failed before the change and passes.
Existing raster regressions protect the tighter envelope. The old test that
expected a control-point-derived left edge now asserts the analytic result.

Actual Windows run 34618051617 (reference branch commit 0733fc2) compares six
same-input cases: identity round/square bounds exactly match at 1e-6; the other
four differ. Five enclose WPF bounds; transformed round-right differs by
-0.00094719 units. No tolerance was relaxed. All six Flutter pixel captures
remain enclosed. The workflow equality gate remains red correctly; this is
not WPF raster or full-app parity. Evidence: windows-34618051617.

## 0.8.14 — Straight bevel/miter edge envelopes

Use segment rectangles for straight bevel/miter paths, then add endpoint caps
and miter tips. Existing round/curved envelopes remain unchanged. Independent
analytic tests cover the tighter bevel triangle and miter-limit fallback, while
all 108 actual raster join cases remain enclosed. Earlier round-padding numeric
expectations were replaced with analytic edge expectations, not removed.

The same-input comparison with Windows 34596923312 remains strict: no exact
1e-6 matches in this join corpus. Identity/plain/butt bevel edge difference is
about 0.00000141 units; repeated-vertex bevel differences reach 3.205686 units,
and affine/plain bevel cases differ by up to 0.846239. Do not interpret tighter
Flutter bounds as full WPF parity. Evidence: join-tight-20260911.
