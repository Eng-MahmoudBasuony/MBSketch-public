# Architecture and development guide

[Back to MBSketch](../README.md) · [Find and change editor behavior](EDITOR_GUIDE.md)

## Is the engine Dart, Flutter, or native?

**The app and rendering engine are written in Dart.** Flutter provides the UI, `dart:ui` canvas, paths, pictures, images and the Skia/Impeller rendering backend.

The Dart engine in `lib/core/rendering` handles SVG geometry, drawing timing, hand movement, camera effects, transitions, backgrounds, and frame preparation. The canvas, preview, and export share this implementation.

Native code is used only at integration boundaries:

| Part | Language/runtime | Why it exists |
| --- | --- | --- |
| App UI and state | Dart + Flutter | Widgets, Cubits, interaction and responsive layout |
| Drawing engine | Dart + `dart:ui` | SVG paths, text outlines, timing, camera and RGBA frames |
| Arabic shaping | HarfBuzz through Dart FFI or local WebAssembly | GSUB/GPOS, joining, ligatures and glyph outlines |
| Video/audio encoding | FFmpeg through FFmpegKit | H.264, ProRes, AAC/PCM, trim, delay and mixing |
| Web encoding | JavaScript bridge + FFmpeg WebAssembly | Local MP4 encoding inside the browser |
| Platform runners | Swift/Objective-C, Kotlin/Java, C++ | Standard Flutter host apps and plugin registration |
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
| `app` | Bootstrap, app composition and lifecycle | Composes features and core dependencies |
| `core` | Shared document/media contracts, rendering, typography and platform boundaries | Does not import product features or app composition |
| `features/<name>/presentation/<screen>` | View, screen Cubit, State, local widgets | Uses domain models and operations |
| `features/<name>/domain` | Rules, contracts, document and session owners, use cases | No imports from feature data or presentation |
| `features/<name>/data` | Files, preferences, platform adapters and conditional factories | Implements domain contracts |
| `l10n` | ARB catalogs and generated typed English/Arabic resources | Views resolve labels at the UI boundary |

A screen owns its local Cubit and controls. The editor keeps one committed
document in `editor/domain/document/editor_cubit.dart`. Its operations in
`editor/domain/use_cases` share that history. A session used by multiple
workflows lives in the owning feature's `domain/sessions`. For example, scene
sync runs both in its dialog and during automated direction. Keep pure rules
separate from these stateful sessions. Preserve same-library State parts.

Only `data`, `domain` and `presentation` belong directly under a feature.
Add only the layers the feature uses. Put a screen entry in
`presentation/<screen>/<name>_route.dart`. It owns navigation, context
checks and presentation of the result. Callers import the route directly.
Dialogs and leaf widgets do not re-export routes.

Use focused factories in [app/di](../lib/app/di) for concrete dependencies.
The structure check rejects imports from presentation into data, including cross-feature imports. Inject the operation or import the factory for the workflow you open. The library and scene audio
factories supply operations and previews without creating artificial routes.
For external services, keep the contract in domain and the adapter in data.

Example flow for narration volume:

1. [The route](../lib/features/audio_leveling/presentation/audio_leveling/audio_leveling_route.dart)
   accepts the current document and the borrowed waveform service.
2. [The factory](../lib/app/di/audio_leveling_dependencies.dart) opens the
   local engine and supplies it to a fresh draft Cubit.
3. The route presents the dialog. [DependencyScope](../lib/app/di/injection_container.dart)
   releases the Cubit before the engine on completion or failure. Register a
   resource immediately after acquisition. Keep borrowed services outside
   the release list. Owners with explicit ownership transfer, such as the
   director session, keep their own cleanup order.

Views render prepared immutable data and send named intentions. AppInfo uses
separate About and release-history pages over one installed-metadata snapshot;
the archive stays lazy. Its route opens immediately; a lifecycle-owned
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
│   ├── di/                          # Per-workflow factories and resource scopes
│   └── lifecycle/                    # App exit review
├── core/
│   ├── document/                     # Shared project/graphic models
│   ├── generation/                   # Shared AI request/result contracts
│   ├── media/                        # Common audio/image contracts and adapters
│   ├── platform/                     # File pickers and platform integrations
│   └── rendering/                    # Shared planning, SVG, text and renderer
├── features/
│   ├── editor/
│   │   ├── domain/
│   │   │   ├── document/             # Committed document and history
│   │   │   └── use_cases/            # Read context, prepare edit, commit edit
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
│       ├── domain/                   # When models/rules/contracts need it
│       └── data/                     # When an external implementation exists
└── l10n/                            # ARB catalogs, generated APIs and UI facade
```

Feature ownership follows the existing flows:

| Feature | Presentation | Domain and data responsibilities |
| --- | --- | --- |
| `editor`, `home`, `startup` | Editor shell, home and startup screens | Document/history, previews, startup sessions and assets |
| `project_files`, `library` | Save/recent/library screens | Save/import operations, library queries, preferences/files |
| `drawing`, `drawing_order`, `layers` | Tools, order draft and layer workspace | Drawing owner, geometry, shared order policy and committed edits |
| `text_editing`, `image_elements`, `hand_settings` | Text/image/hand dialogs | Preparation, font/image/hand data and validation |
| `camera_workspace`, `focus`, `timeline_view`, `segment_preview` | Camera/focus/timeline/preview controls | Existing timing, framing, playback and preview operations |
| `scene_audio`, `audio_leveling`, `scene_sync` | Audio, leveling and sync dialogs | Audio rules, source/preparation adapters and sync sessions |
| `scene_settings`, `project_settings`, `output_variants` | Settings and output dialogs | Existing validated drafts, variants and edit operations |
| `reference_studio`, `script_studio`, `technical_studio`, `design_profiles`, `video_director` | Generation/review workspaces | Generation sessions, pure contracts, processing and provider adapters |
| `video_annotation` | Workspace and per-dialog subfolders | Video document/session owners, media access and native implementations |
| `export_session`, `platform_export`, `snapshot` | Export/progress controls | Export lifecycle, delivery contracts and platform adapters |
| `appearance`, `app_info`, `design_system` | Theme/locale/about/shared controls | Existing preferences and shared interaction behavior |

### Reuse and responsive UI

A reusable layout/interaction belongs in `design_system/presentation`; each screen
selects its own compact/wide composition using the existing shared workspace
policies. The split interaction owns focus, pointer and keyboard resizing; its
editor adapter owns the existing timeline-height preference, limits and ordered
persistence. Canvas/time coordinates remain LTR inside RTL app chrome.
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
The [macOS MCP adapter](architecture/mbsketch-mcp.md) exposes
`get_editor_context` by default. Visual sharing adds `get_scene` and
`render_frame`. The latter borrows the current project plan and artwork store
and calls the shared renderer without changing playback. The editor session owns the connection and revokes its
document grant on replacement, close or explicit Stop. Editable grants route duration, ink, hand and stroke edits through PrepareDocumentEdit and CommitDocumentEdit. Ask requires local approval and Full access commits directly. Read only excludes write handlers.

Future MCP/CLI adapters translate immutable request payloads into these existing
operations. Read tools return a snapshot; preparation returns a reviewable
proposal; the editor uses the validated commit operation with its original
document/scene identity. The feature operation retains eligibility, cancellation,
stale-result handling and one-step Undo/Redo. The adapter must not evaluate
arbitrary Dart or manipulate the project's JSON/history behind `EditorCubit`.
Editing and user-facing proposal review remain future work.

### Following a Reference Studio edit

The [visual editor](../lib/features/reference_studio/presentation/reference_editor/reference_dialog.dart)
and automated production call the same [ReferenceCubit](../lib/features/reference_studio/domain/sessions/reference_cubit.dart).
The caller owns the session. A dialog borrows it and keys the workspace to its identity.

| Change | Owner under `reference_studio/domain` | Invariant |
| --- | --- | --- |
| Prompt, style or board edits | `reference_draft_edits.dart` and `reference_document_edits.dart` | Return an immutable draft and keep unrelated boards intact. |
| Load, clear or undo a prompt | `sessions/reference_draft_session.dart` | Keep approved boards. A failed undo remains retryable. |
| Cancellation and storage | `sessions/reference_operation_controller.dart` and `sessions/reference_draft_writer.dart` | Invalidate stale callbacks, serialize writes and publish only current saves. |
| Plan and generate | `use_cases/planning`, `use_cases/generation` and `sessions/reference_generation_sessions.dart` | Resume only matching checkpoints. Save the candidate before completing generation. |
| Trace or prepare approved artwork | `use_cases/regions` and `use_cases/preparation` | Save each conversion for retry. Leave the committed editor history to the caller. |

For example, follow `approve` to `approveBoard`, then the draft writer and the saved state.
Exercise this path with `test/reference_document_edits_test.dart`. The session and
dialog tests cover superseded operations and replacing the borrowed session.

### Following a studio request

| Entry point | Follow the work | Behavior to preserve |
| --- | --- | --- |
| [SceneSyncCubit](../lib/features/scene_sync/domain/sessions/scene_sync_cubit.dart) | `SyncInputSession` handles picker requests. `SyncSceneLinks` matches narration to artwork. `SyncAnalysis` runs transcription and optional accent review. `PrepareSyncPreview` compiles the draft. | Ignore superseded imports, retry failed snapshots and commit only against the captured editor revision. |
| [StudioCubit](../lib/features/script_studio/domain/sessions/studio_cubit.dart) | See `studio_account_session.dart` for model choices and `request_studio_plan.dart` and `request_studio_drawing.dart` for generation. `complete_scene_drawings.dart` rechecks the original scene after each saved drawing. `studio_document_edits.dart` applies the result. | Drain accepted input writes. A redraw targets the scene that requested it even when selection changes. |
| [DirectorCubit](../lib/features/video_director/presentation/director/director_cubit.dart) | `restoreDirectorSession` reads state before the Cubit installs the profile. `RunDirectorTurn` coordinates commands. `DirectorSessionWriter` serializes conversation and style writes. | Persist the user turn before side effects. A failed write must allow retry. Reject new work while closing. |

The timing-sensitive cases are exercised in `test/studio_session_ordering_test.dart`,
`test/scene_sync_clip_order_test.dart` and `test/scene_sync_snapshot_retry_test.dart`.

### Where to change a behavior

| Behavior | Owner | Invariant |
| --- | --- | --- |
| Undo and gestures | [Project history](../lib/features/editor/domain/document/project_history.dart) and [selection](../lib/features/editor/domain/document/scene_selection.dart) | The editor commits a gesture once. History retains the original project snapshots. |
| Local graphic library | [Index and recovery](../lib/features/project_files/data/indexed_graphic_library.dart) | Preserve existing project paths and serialized asset identities. |
| Repair and separation | [Repair sources](../lib/features/reference_studio/domain/use_cases/load_repair_sources.dart) and [review](../lib/features/reference_studio/domain/reviews/artwork_separation_review.dart) | Both operations validate and crop the same original pixels. A proposed change stays in the draft until approved. |
| Narration timing | [Scheduling policy](../lib/features/scene_sync/domain/sync_scheduler.dart) | Each call owns its plan. Resolve reveal order before placing immediate marks and filling idle gaps with deferred emphasis. |
| SVG and ink | [SVG traversal](../lib/core/rendering/svg_contours.dart) and [compositor](../lib/core/rendering/renderer.dart) | The scene painter and hand painter share preview and export transforms. |
| Video workspace | [Route](../lib/features/video_annotation/presentation/workspace/video_workspace_route.dart) | The route releases the importer and file resources. Page controls borrow the active session. |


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

English/Arabic wording lives in `lib/l10n/arb` and is generated with Flutter gen_l10n. Presentation uses `context.l10n`; existing dynamic app messages retain the generated compatibility boundary in `app_strings.dart`. The UI uses Inter for Latin text and Tajawal for Arabic. Layout supports RTL/LTR, while canvas coordinates and timeline direction remain document/time coordinates and are not mirrored as text layout.

Every new widget should be tested with Arabic, English, narrow width and long labels.

## Adding a feature safely

1. Add persistent data to the domain model with `copyWith`, JSON and a backward-compatible default.
2. Put feature rules in its `domain` and shared rendering calculations in `core/rendering`; add a focused regression test.
3. Use a Cubit only when the feature owns mutable app/view state.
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

