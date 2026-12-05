# Architecture and development guide

[Back to MBSketch](../README.md)

## Is the engine Dart, Flutter, or native?

**The application and rendering engine are written in Dart.** Flutter provides the UI, `dart:ui` canvas, paths, pictures, images and the Skia/Impeller rendering backend.

The Dart engine in `lib/core/rendering` handles SVG geometry, drawing timing, hand movement, camera effects, transitions, backgrounds, and frame preparation. The canvas, preview, and export share this implementation.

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

Flutter renders each frame. FFmpeg receives raw RGBA frames from Dart, encodes them, and mixes in the audio.

## Feature ownership and dependency direction

The source is organized by product feature. Each feature owns its screen-specific
presentation, domain rules and data adapters. A layer is added only when it has a
real responsibility; a simple dialog does not need empty layers or a pass-through
use case.

| Location | Responsibility | Allowed direction |
| --- | --- | --- |
| `app` | Bootstrap, application composition and lifecycle | Composes features and core dependencies |
| `core` | Shared document/media contracts, rendering, typography and platform boundaries | Does not import product features or app composition |
| `features/<name>/presentation/<screen>` | View/dialog, screen Cubit, immutable State and local widgets | Uses application workflows and domain models |
| `features/<name>/application` | Document, session and operation owners; meaningful use cases | Coordinates domain and explicitly supplied dependencies |
| `features/<name>/domain` | Models, rules, validation and small dependency contracts | Does not import feature application, presentation or data |
| `features/<name>/data` | Files, preferences, platform implementations and conditional factories | Implements the feature's dependency contracts |
| `l10n` | Authored ARB messages and generated typed English/Arabic resources | Presentation resolves messages; existing application feedback retains its compatibility boundary |

Cubit remains the state-management mechanism. Presentation Cubits own a dialog
or interaction draft. Headless owners such as `EditorCubit`, `DrawingCubit`,
`StartupCubit`, export and generation sessions remain in application; moving them
under a screen would make their ownership misleading. Same-library State parts
keep existing type identity and private-member access.

Feature-root entry points (`*_feature.dart`) explicitly compose platform/data
adapters and their owning sessions. Existing presentation import paths may export
these entries for compatibility. Presentation navigation retains routes, dialog
results and context checks; business owners never receive `BuildContext`.
Construction and cleanup use one lifetime boundary, including partial acquisition
and route-construction failure. Borrowed editor/artwork services are not disposed.

Views render prepared immutable data and send named intentions. AppInfo uses
separate About and release-history pages over one installed-metadata snapshot;
the archive stays lazy. Its single feature entry opens immediately; a lifecycle-owned
FutureBuilder renders loading, failure/retry and ready content for this finite read.
No AppInfo Cubit is retained. Navigation rejects repeated entry/history/license
requests per Navigator until route removal, including Navigator disposal.
Preview owners cache one plan per immutable draft and
invalidate review on replacement. File selection is lazy so the owning Cubit can
reject duplicate/stale requests before invoking a platform chooser. Controllers,
focus, localization, theme, crop geometry and viewport-dependent layout stay in
presentation. A bounded locale-dependent filter is also presentation, rather
than a reason to create a new business layer.

Shared preview and export still use the same `ProjectPlan`, `ArtworkStore` and
`DoodleRenderer`. This reorganization does not introduce another renderer,
persistence format, drawing sequence or Undo stack.

## Source structure

```text
lib/
├── main.dart                         # Binding, font licenses and runApp
├── app/
│   ├── bootstrap/                    # App composition and startup registration
│   └── lifecycle/                    # Application exit review
├── core/
│   ├── document/                     # Shared project/graphic models
│   ├── generation/                   # Shared AI request/result contracts
│   ├── media/                        # Common audio/image contracts and adapters
│   ├── platform/                     # File pickers and platform integrations
│   └── rendering/                    # Shared planning, SVG, text and renderer
├── features/
│   ├── editor/
│   │   ├── application/
│   │   │   ├── editor_cubit.dart      # Committed document and history owner
│   │   │   └── use_cases/             # Read context, prepare edit, commit edit
│   │   ├── domain/                   # Context/proposal validation values
│   │   └── presentation/editor_window/
│   ├── drawing_order/
│   │   ├── domain/                   # Scope, ordering policy and validation
│   │   └── presentation/order_editor/
│   │       ├── drawing_order_dialog.dart
│   │       ├── drawing_order_cubit.dart
│   │       ├── drawing_order_state.dart
│   │       └── widgets/              # Only if screen-specific widgets need it
│   ├── design_system/presentation/
│   │   ├── typography/               # AppText roles, selectable text
│   │   ├── buttons/                  # Material variants, loading, icon actions
│   │   ├── fields/                   # Text/form fields and stable NumericField
│   │   ├── images/                   # Explicit raster/SVG sources, borrowed raw images
│   │   ├── dialogs/                  # Native dialog surfaces
│   │   ├── feedback/                 # Progress and existing feedback
│   │   ├── layout/                   # Responsive workspace policies
│   │   ├── panels/                   # Reusable split interaction
│   │   ├── settings/                 # Shared settings controls
│   │   └── widgets/                  # Existing shared UI primitives
│   └── <feature>/
│       ├── presentation/<screen>/    # View, Cubit, State, widgets
│       ├── application/              # When workflow/session ownership needs it
│       ├── domain/                   # When models/rules/contracts need it
│       └── data/                     # When an external implementation exists
└── l10n/                            # ARB catalogs, generated APIs and UI facade
```

Feature ownership follows the existing flows:

| Feature | Presentation | Application/domain/data responsibilities |
| --- | --- | --- |
| `editor`, `home`, `startup` | Editor shell, home and startup screens | Document/history, previews, startup sessions and assets |
| `project_files`, `library` | Save/recent/library screens | Save/import operations, library queries, preferences/files |
| `drawing`, `drawing_order`, `layers` | Tools, order draft and layer workspace | Drawing owner, geometry, shared order policy and committed edits |
| `text_editing`, `image_elements`, `hand_settings` | Text/image/hand dialogs | Preparation, font/image/hand data and validation |
| `camera_workspace`, `focus`, `timeline_view`, `segment_preview` | Camera/focus/timeline/preview controls | Existing timing, framing, playback and preview operations |
| `scene_audio`, `audio_leveling`, `scene_sync` | Audio, leveling and sync dialogs | Audio rules, source/preparation adapters and sync sessions |
| `scene_settings`, `project_settings`, `output_variants` | Settings and output dialogs | Existing validated drafts, variants and application operations |
| `reference_studio`, `script_studio`, `technical_studio`, `design_profiles`, `video_director` | Generation/review workspaces | Generation sessions, pure contracts, processing and provider adapters |
| `video_annotation` | Workspace and per-dialog subfolders | Video document/session owners, media access and native implementations |
| `export_session`, `platform_export`, `snapshot` | Export/progress controls | Export lifecycle, delivery contracts and platform adapters |
| `appearance`, `app_info`, `design_system` | Theme/locale/about/shared controls | Existing preferences and shared interaction behavior |

### Reuse and responsive UI

A reusable layout/interaction belongs in `design_system/presentation`; each screen
selects its own compact/wide composition using the existing shared workspace
policies. The split interaction owns focus, pointer and keyboard resizing; its
editor adapter owns the existing timeline-height preference, limits and ordered
persistence. Canvas/time coordinates remain LTR inside RTL application chrome.
There is no additional Cubit or settings system for breakpoints.

Common controls are custom Widgets composed over native Flutter Widgets;
[shared UI components](architecture/shared-ui.md) documents their APIs and ownership.
Resolve translation before rendering (`AppText(context.l10n.save)`); theme,
localization, operation state and document rendering retain separate owners.

### Use cases

Existing import, preview, text, audio, output and video workflows are reused.
`ReadEditorContext`, `PrepareDocumentEdit` and `CommitDocumentEdit` provide a narrow
path for automation clients: read a snapshot, prepare a validated proposal, then
commit through `EditorCubit`. They borrow dependencies, preserve history and
stale-result checks, and do not duplicate document planning or resource ownership.
No MCP transport or plugin is introduced by this structure change.

Future MCP/CLI adapters translate immutable request payloads into these existing
operations. Read tools return a snapshot; preparation returns a reviewable
proposal; application uses the validated commit operation with its original
document/scene identity. The feature operation retains eligibility, cancellation,
stale-result handling and one-step Undo/Redo. The adapter must not evaluate
arbitrary Dart or manipulate the project's JSON/history behind `EditorCubit`.
Transport exposure and user-facing review are separate implementation work,
not implied by preparing this shared command boundary.

## The Dart rendering engine

### `ArtworkStore` — decoding and cache

`lib/core/rendering/artwork.dart` converts a domain `Graphic` into an `Artwork`. An artwork contains:

- Settled `ui.Picture` used after drawing finishes.
- Intrinsic drawing size.
- Ordered Flutter `Path` objects used during animation.
- `PathMetric` objects used for length and hand position.
- Separate stroke timing lengths.
- Optional clipping paths and import warnings.

Results are cached by graphic content. Preview and export reuse the cached vectors instead of parsing SVG or shaping text every frame.

### `SvgContours` — animated SVG geometry

`lib/core/rendering/svg_contours.dart` is a custom Dart SVG geometry reader. It walks the XML tree in document order and handles paths, lines, rectangles, circles, ellipses, polygons, groups, transforms, viewports, `use`, styles and supported clipping.

The settled image still comes from `flutter_svg`. The custom parser exists because animation needs ordered contours, timing lengths and a point for the drawing hand; a finished picture alone cannot provide those values.

Supporting files have one responsibility each:

- `svg_style.dart`: presentation attributes and CSS resolution.
- `svg_path_bounds.dart`: analytic transformed path bounds.
- `svg_line_bounds.dart`: precise stroked-line cap bounds.
- `svg_stroke_lengths.dart`: explicit-segment timing lengths.
- `stroke_reveal.dart`: converts progress into visible dash intervals.

### Text engine

`lib/core/rendering/text/shaped_text.dart` uses conditional exports:

- Native platforms load `shaped_text_native.dart`.
- Web loads `shaped_text_web.dart`.

The native implementation calls HarfBuzz through `dart:ffi`; Web calls the bundled official `harfbuzzjs` WebAssembly module through a small JavaScript interop bridge. Flutter resolves visual BiDi runs, HarfBuzz applies GSUB/GPOS and returns positioned glyphs, and each backend converts glyph curves directly into Flutter `Path` objects. The same outline drives composer preview, canvas animation and export.

Both native and web targets render Arabic as vector outlines. The web build runs the bundled WebAssembly module locally.

### Runtime planning

`lib/core/rendering/timeline.dart` compiles editable data into runtime objects:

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

`lib/core/rendering/renderer.dart` is a Dart compositor using `Canvas`, `Paint`, `Path`, `ui.Picture` and `ui.Image`.

For every frame it:

1. Resolves the scene or transition state.
2. Paints the selected board background or opens a transparent layer.
3. Applies the camera transform.
4. Visits graphics in layer and timeline order.
5. Draws settled artwork or the current stroke reveal.
6. Places the hand using the current path tangent.
7. Composites the transition overlay.

The renderer outputs straight RGBA pixels. The checkerboard is editor-only; transparent export retains real alpha. Transparent transitions erase with `BlendMode.dstOut`.

<img src="../docs/images/layers-panel.png" width="320" alt="Layers, timing and element properties in the dark theme">

*Layers panel captured by the UI regression fixture; sample elements are test data.*

## State management and data flow

### Domain models

`lib/core/document/domain/project.dart` defines `DoodleProject`, `ProjectSettings`, `Scene`, `Graphic`, `CameraMove` and `AudioClip`. Properties are final and lists are unmodifiable. Every edit creates a new value through `copyWith`.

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

Video preview and export do not add a personal logo, including for older projects
with saved watermark flags. The optional logo setting applies only to saved snapshots.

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

English/Arabic wording lives in `lib/l10n/arb` and is generated with Flutter gen_l10n. Presentation uses `context.l10n`; existing dynamic application messages retain the generated compatibility boundary in `app_strings.dart`. The UI uses Inter for Latin text and Tajawal for Arabic. Layout supports RTL/LTR, while canvas coordinates and timeline direction remain document/time coordinates and are not mirrored as text layout.

Every new widget should be tested with Arabic, English, narrow width and long labels.

## Adding a feature safely

1. Add persistent data to the domain model with `copyWith`, JSON and a backward-compatible default.
2. Put feature rules in its `domain` and shared rendering calculations in `core/rendering`; add a focused regression test.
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

