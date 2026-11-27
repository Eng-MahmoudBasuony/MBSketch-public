<img src="assets/branding/mbsketch-symbol.png" width="150" alt="MBSketch logo">

# MBSketch

Cross-platform whiteboard animation editor built with Flutter.

**Platforms:** macOS · Windows · Linux · Android · iOS · Web<br>
**Current version:** `0.8.173+238`

<p dir="rtl" align="right">
MBSketch هو محرر Whiteboard Animation مكتوب بـFlutter، يدعم العربي والإنجليزي وRTL، ويرسم SVG والنصوص كـVector مع حركة يد وكاميرا وصوت وتصدير عادي أو شفاف. المشروع له واجهة وهوية وإضافات خاصة بـMBSketch؛ تفاصيل المصدر والتراخيص موضحة في قسم الإسنادات بالأسفل.
</p>

> Actively developed. Tests establish the behavior they cover; platform and rendering limitations are documented below.

![MBSketch editor](docs/images/editor-en.png)

## Public source snapshot

MBSketch is under active development. This public snapshot includes the editor,
shared Dart renderer, local platform integration, tests and third-party notices.
It is licensed under **AGPL-3.0**; see [LICENSE](LICENSE) and
[third-party notices](docs/THIRD_PARTY.md). Existing upstream attribution is retained.
Owner-supplied asset permissions are documented in [ASSET_PERMISSIONS.md](ASSET_PERMISSIONS.md).

See the [publication review](docs/publication/review-2026-11-27.md) and
[contribution guide](CONTRIBUTING.md) for scope and verification requirements.

The application version is recorded in `assets/releases/history.json`.
The macOS build is the primary local validation target; other platforms require
the platform-specific checks listed below. A successful build is not a guarantee
of visual parity, device support, or performance on every machine.

## What you can build

- Animated SVG and vector text, including Arabic shaping and RTL layouts.
- Editable scenes, layers, drawing order, camera moves, hand calibration and Undo/Redo.
- Narration, writing sounds and audio/video export through shared timeline calculations.
- Script/reference design workflows with an optional account-backed AI integration.
- Experimental video annotation, tracking and scene synchronization tools.

Core editing, rendering and export are local. Optional AI workflows require a
compatible provider/account and consume its allowance; publishing this source
does not include credentials, subscriptions or generated user projects.

## Build requirements

Use a compatible Flutter SDK (the publication check uses Flutter 3.47.9 / Dart
3.13.7), Xcode and its command-line tools for macOS. Install CMake for the
Apple Silicon video helpers. Native test/export tooling also uses FFmpeg and
FFprobe. The first macOS build fetches and compiles a pinned OpenCV source tree;
allow network access and additional build time. The helper cache is separate
from project media. Other platform setup follows Flutter's platform toolchains.

```sh
# macOS build/test tools, when not already installed
brew install cmake ffmpeg
```

## Quick start

```bash
# Flutter with Dart 3.13.2 or newer compatible with pubspec.yaml
flutter pub get
flutter run -d macos
```

```bash
# Open a seeded demo instead of the launch screen
flutter run -d macos --dart-define=DEMO=true

# Web
flutter run -d chrome

# List available targets
flutter devices
```

## Is the engine Dart, Flutter, or native?

**The application and rendering engine are written in Dart.** Flutter provides the UI, `dart:ui` canvas, paths, pictures, images and the Skia/Impeller rendering backend.

<p dir="rtl" align="right">
الـEngine ليس C# وليس C++ أو Swift. حسابات SVG، توزيع التوقيت، حركة اليد، الكاميرا، الانتقالات، الخلفيات وتجهيز كل Frame موجودة داخل <code>lib/engine</code> ومكتوبة Dart. نفس الكود يعمل للـCanvas والـPreview والـExport.
</p>

Native code is used only at integration boundaries:

| Part | Language/runtime | Why it exists |
| --- | --- | --- |
| App UI and state | Dart + Flutter | Widgets, Cubits, interaction and responsive layout |
| Drawing engine | Dart + `dart:ui` | SVG paths, text outlines, timing, camera and RGBA frames |
| Arabic shaping | HarfBuzz through Dart FFI or local WebAssembly | GSUB/GPOS, joining, ligatures and glyph outlines |
| Video/audio encoding | FFmpeg through FFmpegKit | H.264, ProRes, AAC/PCM, trim, delay and mixing |
| Web encoding | JavaScript bridge + FFmpeg WebAssembly | Local MP4 encoding inside the browser |
| Platform runners | Swift/Objective-C, Kotlin/Java, C++ | Standard Flutter host applications and plugin registration |
| Original C# code | Reference only | Formula comparison and port verification; not shipped in MBSketch |

<p dir="rtl" align="right">
إذًا المشروع ليس “Flutter UI فوق Native Engine”. هو Flutter/Dart product كامل، ويستدعي Native libraries فقط في المهام التي تحتاج codec أو text-shaping متخصص. لا يوجد MethodChannel مخصص لمحرك الرسم الحالي؛ الـFFI والـplugins يديرهم Flutter packages المذكورة بالأسفل.
</p>

## Technology stack

### Flutter and state

| Package | Responsibility |
| --- | --- |
| `flutter` | Widgets, gestures, canvas, images, themes and platform shell |
| `flutter_localizations` | Locale integration and RTL foundation |
| `flutter_bloc` | Cubit and reactive immutable state |
| `shared_preferences` | Recovery, recent projects, library and preferences |
| `file_picker` | Project, SVG, audio, font and custom-hand files |

### Vector engine and typography

| Package | Responsibility |
| --- | --- |
| `flutter_svg` | Builds the settled SVG `ui.Picture` |
| `xml` | Parses the SVG document tree |
| `path_parsing` | Normalizes SVG path commands |
| `path_drawing` | Converts SVG path data to Flutter `Path` |
| `vector_math` | Affine matrices and transforms |
| `glyph_path` / `glyph_path_flutter` | Converts font glyphs into vector outlines |
| `harfbuzz_ffi` | Native text shaping and glyph drawing callbacks |
| `ffi` | Safe Dart access to HarfBuzz C APIs |
| `harfbuzzjs` (vendored Web runtime) | WebAssembly shaping and vector glyph commands without network access |

### Audio and export

| Package | Responsibility |
| --- | --- |
| `audioplayers` | Preview music and voiceover playback |
| `ffmpeg_kit_flutter_new` | Bundled native FFmpeg sessions and pipes |
| `archive` | PNG frame sequence ZIP files |
| `path_provider` | App-owned temporary and cache locations |
| `crypto` | Content-derived names for staged audio |
| `http` | Optional downloadable fonts |

<p dir="rtl" align="right">
كل dependency لها سبب مباشر. Flutter يرسم الـFrames؛ FFmpeg لا يرسم المشروع، بل يستقبل Raw RGBA Frames من Dart ثم يضغطها ويضيف الصوت.
</p>

## High-level architecture

```text
Presentation / Flutter Widgets
          │ user intent + BlocBuilder
          ▼
Application / Cubits + immutable states
      ┌───┴──────────────┐
      ▼                  ▼
Domain models        Dart Engine
project data         geometry / timing / rendering
      │                  │
      └────────┬─────────┘
               ▼
Infrastructure
files / preferences / audio / FFmpeg / platform APIs
```

| Layer | What belongs there | What does not belong there |
| --- | --- | --- |
| `presentation` | Widgets, dialogs, menus, responsive layout | Geometry and export formulas |
| `application` | Cubits, state transitions, user workflows | Canvas painting details |
| `domain` | Immutable project models and repository contracts | Flutter UI |
| `engine` | Pure geometry, timing, rendering and frame resolution | File picker and preferences |
| `infrastructure` | Files, persistence, playback, codecs and platform differences | Product UI |

<p dir="rtl" align="right">
أهم architectural rule: أي behavior يؤثر على الفيديو يوضع في مسار مشترك. الـCanvas والـPreview والـExport يعتمدوا على نفس <code>ProjectPlan</code> و<code>DoodleRenderer</code> بدل وجود ثلاث implementations مختلفة.
</p>

## Source structure

```text
lib/
├── main.dart
├── domain/
│   ├── project.dart                 # Project, Scene, Graphic, Camera, Audio
│   ├── board_background.dart
│   ├── text_format.dart
│   └── library_repository.dart
├── application/
│   ├── editor_cubit.dart
│   ├── library_cubit.dart
│   ├── text_editor_cubit.dart
│   ├── waveform_cubit.dart
│   ├── language_cubit.dart
│   └── font_download_cubit.dart
├── engine/
│   ├── artwork.dart
│   ├── artwork_placement.dart
│   ├── renderer.dart
│   ├── timeline.dart
│   ├── export_timeline.dart
│   ├── audio_timeline.dart
│   ├── stroke_reveal.dart
│   ├── svg_contours.dart
│   ├── svg_style.dart
│   ├── svg_path_bounds.dart
│   ├── svg_line_bounds.dart
│   ├── svg_stroke_lengths.dart
│   ├── snapping.dart
│   ├── waveform.dart
│   └── text/
├── infrastructure/
│   ├── project_store.dart
│   ├── project_importer.dart
│   ├── audio_playback.dart
│   ├── waveform_decoder_*.dart
│   ├── export_service.dart
│   └── video_encoder_*.dart
├── presentation/
│   ├── editor_app.dart
│   ├── settings/
│   ├── text_editor/
│   ├── library/
│   ├── layers/
│   ├── menus/
│   ├── export/
│   └── app_info/
└── l10n/app_strings.dart
```

## The Dart rendering engine

### `ArtworkStore` — decoding and cache

`lib/engine/artwork.dart` converts a domain `Graphic` into an `Artwork`. An artwork contains:

- Settled `ui.Picture` used after drawing finishes.
- Intrinsic drawing size.
- Ordered Flutter `Path` objects used during animation.
- `PathMetric` objects used for length and hand position.
- Separate stroke timing lengths.
- Optional clipping paths and import warnings.

Results are cached by graphic content. Preview and export reuse the cached vectors instead of parsing SVG or shaping text every frame.

### `SvgContours` — animated SVG geometry

`lib/engine/svg_contours.dart` is a custom Dart SVG geometry reader. It walks the XML tree in document order and handles paths, lines, rectangles, circles, ellipses, polygons, groups, transforms, viewports, `use`, styles and supported clipping.

The settled image still comes from `flutter_svg`. The custom parser exists because animation needs ordered contours, timing lengths and a point for the drawing hand; a finished picture alone cannot provide those values.

Supporting files have one responsibility each:

- `svg_style.dart`: presentation attributes and CSS resolution.
- `svg_path_bounds.dart`: analytic transformed path bounds.
- `svg_line_bounds.dart`: precise stroked-line cap bounds.
- `svg_stroke_lengths.dart`: explicit-segment timing lengths.
- `stroke_reveal.dart`: converts progress into visible dash intervals.

### Text engine

`lib/engine/text/shaped_text.dart` uses conditional exports:

- Native platforms load `shaped_text_native.dart`.
- Web loads `shaped_text_web.dart`.

The native implementation calls HarfBuzz through `dart:ffi`; Web calls the bundled official `harfbuzzjs` WebAssembly module through a small JavaScript interop bridge. Flutter resolves visual BiDi runs, HarfBuzz applies GSUB/GPOS and returns positioned glyphs, and each backend converts glyph curves directly into Flutter `Path` objects. The same outline drives composer preview, canvas animation and export.

<p dir="rtl" align="right">
النص العربي لا يتحول إلى Screenshot ولا يُرسم كـText فوق الفيديو. هو Vector outlines حقيقية على Native وWeb، وتشغيل WebAssembly محلي داخل ملفات التطبيق ولا يحتاج اتصالًا بالإنترنت.
</p>

### Runtime planning

`lib/engine/timeline.dart` compiles editable data into runtime objects:

```text
DoodleProject
└── SceneSegment
    ├── transition interval
    └── ScenePlan
        ├── GraphicPlan[]
        └── CameraTimeline
```

`ProjectPlan.build` loads artwork, computes sequential delay/duration windows and prepares camera timelines. `CameraTimeline` sorts effects once and resolves scale/translation for any timestamp.

`export_timeline.dart` generates deterministic 30fps samples. It matches .NET midpoint-to-even frame rounding and appends a 15-frame final hold. Preview uses continuous time; export uses explicit samples.

### `DoodleRenderer` — frame compositor

`lib/engine/renderer.dart` is a Dart compositor using `Canvas`, `Paint`, `Path`, `ui.Picture` and `ui.Image`.

For every frame it:

1. Resolves the scene or transition state.
2. Paints the selected board background or opens a transparent layer.
3. Applies the camera transform.
4. Visits graphics in layer and timeline order.
5. Draws settled artwork or the current stroke reveal.
6. Places the hand using the current path tangent.
7. Composites the transition overlay.

The renderer outputs straight RGBA pixels. The checkerboard is editor-only; transparent export retains real alpha. Transparent transitions erase with `BlendMode.dstOut`.

<img src="docs/images/layers-panel.png" width="320" alt="Layers, timing and element properties in the dark theme">

*Layers panel captured by the UI regression fixture; sample elements are test data.*

## State management and data flow

### Domain models

`lib/domain/project.dart` defines `DoodleProject`, `ProjectSettings`, `Scene`, `Graphic`, `CameraMove` and `AudioClip`. Properties are final and lists are unmodifiable. Every edit creates a new value through `copyWith`.

`sourceJson` preserves unknown legacy properties. Opening and saving an older project does not intentionally discard metadata just because the current Flutter model does not understand it.

### Cubits

| Cubit | Responsibility |
| --- | --- |
| `EditorCubit` | Project, scene, selection, undo/redo, clipboard and plan rebuild |
| `LibraryCubit` | Serialized durable graphic/template mutations, indexed search and storage pages of 20 |
| `TextEditorCubit` | Text content, format ranges and render-preview state |
| `WaveformCubit` | Audio peak generation, cache and stale-result protection |
| `LanguageCubit` | Arabic/English locale state |
| `FontDownloadCubit` | Download lifecycle and errors |

`EditorCubit` keeps up to 100 undo states. Async plan rebuilds use a generation token, so a slow old result cannot overwrite a newer edit.

Saved graphics use a compact name/id index and one stored JSON value per graphic. `LibraryCubit` requests only the first 20 matching entries, then fetches further pages on demand. Existing legacy library data migrates after each item is durable and remains untouched as a recovery source; scene copies and project files are independent.

```text
Pointer or menu action
→ Widget sends intent
→ Cubit creates model.copyWith(...)
→ New immutable state + history revision
→ ProjectPlan rebuild
→ BlocBuilder updates affected UI
→ Shared renderer updates canvas and export behavior
→ Autosave stores the model, not a flattened image
```

## Native integration in detail

### HarfBuzz through FFI

`harfbuzz_ffi` bundles native assets. Dart allocates font bytes, creates HarfBuzz blob/face/font objects, shapes Unicode runs and registers native drawing callbacks. Those callbacks construct Dart `Path` curves. Handles and allocations are disposed after shaping.

There is no hand-written Swift/Kotlin text engine in this repository.

### HarfBuzz on Web

`shaped_text_web.dart` sends the same font bytes, BiDi run, size and weight to `web/mb_harfbuzz_bridge.js`. The locally bundled `harfbuzzjs` module applies OpenType shaping and returns glyph clusters, positions and Bezier commands. Dart rebuilds those commands as `ui.Path`, preserving the shared canvas/preview/export pipeline. `tool/verify_web_arabic_shaping.mjs` executes the shipped backend against the bundled Arabic font.

### FFmpegKit

`video_encoder_io.dart` registers an FFmpeg pipe. Dart renders each frame as raw RGBA and writes it into that pipe while FFmpeg encodes concurrently.

- MP4: `libx264`, `yuv420p`, AAC audio.
- ProRes 4444: `prores_ks`, `yuva444p10le`, alpha metadata and PCM audio.
- Audio: `atrim`, `aloop`, `adelay`, `volume`, `amix`.

`waveform_decoder_io.dart` also uses FFmpegKit to decode audio to 48kHz float PCM, then Dart streams those samples into compact peak buckets.

### WebAssembly bridge

Web cannot use `dart:io` or the native FFmpeg plugin. `video_encoder_web.dart` calls functions in `web/encoder_bridge.js` through `dart:js_interop`. The bridge runs the vendored `ffmpeg-core.wasm` locally in the browser.

### Platform runner code

The Swift, Kotlin and C++ files under `macos/`, `ios/`, `android/`, `windows/` and `linux/` are mainly standard Flutter runners, app identity, entitlements and plugin registration. They do not contain a second drawing engine.

## Audio pipeline

`AudioRegion` is the common timing contract for preview and export: clip, start, duration, trim, loop and volume.

`AudioPlayback` controls background music and scene voiceover during preview and seek. Embedded audio is restored into an app-owned staging directory with a SHA-256-derived filename and original extension.

During export, FFmpeg receives the same resolved regions. Tests compare decoded PCM samples for trim, loop, delay and multi-track mixing rather than checking only the process exit code.

## Export pipeline

```text
ProjectPlan
→ ExportSample[]
→ DoodleRenderer
→ straight RGBA frame stream
→ native FFmpegKit or browser FFmpeg WASM
→ encoded output
```

| Output | Video/audio | Transparency | Availability |
| --- | --- | --- | --- |
| MP4 | H.264 + AAC | No | Native and Web |
| MOV | ProRes 4444 + PCM | Yes | macOS, iOS and Android encoder path |
| PNG ZIP | Lossless PNG frames | Yes | All supported Flutter targets |

PNG archives and browser staging enforce a 256MB memory guard. Long projects are better suited to native streaming export. `ExportCancellation` propagates to frame generation, FFmpeg sessions and browser abort.

## Persistence and project compatibility

`ProjectStore` uses `file_picker` for open/save and `SharedPreferencesAsync` for recovery, recent projects, templates and the saved-graphics library.

- Primary extension: `.mbsketch`.
- Older project formats remain importable for backward compatibility.
- Imported fonts, custom hands and audio can be embedded as Base64.
- Linked assets are resolved from their original path or next to the project file.
- Missing assets produce warnings instead of silent deletion.
- Removing a library item does not remove copies already placed in scenes.

## Localization and RTL

English keys pass through `context.tr`; Arabic values live in `lib/l10n/app_strings.dart`. The UI uses Inter for Latin text and Tajawal for Arabic. Layout supports RTL/LTR, while canvas coordinates and timeline direction remain document/time coordinates and are not mirrored as text layout.

Every new widget should be tested with Arabic, English, narrow width and long labels.

## Adding a feature safely

1. Add persistent data to the domain model with `copyWith`, JSON and a backward-compatible default.
2. Put pure calculations in `engine` and add a focused regression test.
3. Use a Cubit only when the feature owns mutable application/view state.
4. Keep Widgets focused on rendering state and sending intent.
5. Reuse the calculation across Canvas, Preview and Export.
6. Add English and Arabic strings; validate RTL and LTR.
7. For a user-visible release, update `assets/releases/history.json`.

```bash
python3 tool/sync_releases.py
python3 tool/sync_releases.py --check
```

The release catalog updates `pubspec.yaml`, `CHANGELOG.md` and the in-app What's New page from one source.

## Validation

```bash
flutter analyze
flutter test
git diff --check
```

Rendering, audio or export work should also run:

```bash
flutter test --dart-define=NATIVE_EXPORT_TEST=true
flutter build macos --release
flutter build web --release --no-web-resources-cdn
```

`NATIVE_EXPORT_TEST` uses installed `ffmpeg`/`ffprobe` for integration tests. Do not enable it in distributed builds.

The suite includes unit, Cubit, Widget/RTL, pixel, PCM audio, export integration and original-C# numeric-reference tests. Do not update a pixel expectation merely to make a test pass; first establish whether the visual change is intended.

## Platform status

| Platform | Flutter UI | Dart engine | Native integrations | Current verification scope |
| --- | --- | --- | --- | --- |
| macOS | Yes | Yes | HarfBuzz + FFmpegKit | Built and exercised locally |
| Windows | Yes | Yes | Package-provided native assets | Build/runtime parity still needs Windows testing |
| Linux | Yes | Yes | Package-provided native assets | Runtime parity still needs Linux testing |
| Android | Yes | Yes | HarfBuzz + FFmpegKit | Builds recorded; physical-device flows pending |
| iOS | Yes | Yes | HarfBuzz + FFmpegKit | Unsigned builds recorded; device signing/testing pending |
| Web | Yes | Yes | FFmpeg WASM + HarfBuzz WASM | Release build, Arabic vector shaping and actual browser canvas smoke verified |

## Current limitations

- No complete original-WPF frame capture set exists to prove pixel parity.
- Skia and WPF can differ in curve flattening, stroke bounds and font rasterization.
- Windows/Linux and physical Android/iOS flows still need real-device verification.
- Final Cut compositing, long export cancellation and same-project WPF performance comparisons remain open.

The live backlog is [REMAINING_PARITY.md](docs/REMAINING_PARITY.md). Do not describe the port as fully identical until those items are closed with real comparative evidence.

## Identity, attribution, assets and licenses

| Key | Value |
| --- | --- |
| Display name | MBSketch |
| Dart package | `mbsketch` |
| Organization | `com.mbsketch` |
| Application ID | `com.mbsketch.app` |
| Project extension | `.mbsketch` |

MBSketch is an independent Flutter port based on the OpenDoodler reference project.
Upstream source and asset attribution are retained in [Third-party notices](docs/THIRD_PARTY.md)
and the [reference manifest](docs/reference_manifest.json), alongside MBSketch-specific changes.

Source provenance and hashes are in `docs/reference_manifest.json`. The main license is in `LICENSE`; font licenses are under `assets/fonts`; third-party notices are in `docs/THIRD_PARTY.md` and `docs/third_party`.

Rebuilding the vendored Web encoder requires Node/npm:

```bash
tool/web_encoder/vendor.sh
```

Running MBSketch itself does not require Node and does not upload project media to an external encoding service.


<div dir="rtl">

شرح إعدادات الفيديو والتوافق مع برامج المونتاج: [دليل المقاسات ومعدلات الإطارات وProRes](docs/VIDEO_FORMATS.md).

</div>
