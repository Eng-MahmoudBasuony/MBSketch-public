<p align="center">
  <img src="assets/branding/mbsketch-symbol.png" width="112" alt="MBSketch">
</p>

<h1 align="center">MBSketch</h1>
<p align="center"><strong>Turn ideas into editable whiteboard animations.</strong></p>
<p align="center">A Flutter editor for vector drawing, Arabic and English text, hand animation, camera moves, narration, and video export.</p>

<p align="center">
  <a href="LICENSE"><img alt="License: AGPL-3.0" src="https://img.shields.io/badge/license-AGPL--3.0-blue"></a>
  <img alt="Flutter 3.47.9" src="https://img.shields.io/badge/Flutter-3.47.9-02569B?logo=flutter">
  <img alt="Dart 3.13.7" src="https://img.shields.io/badge/Dart-3.13.7-0175C2?logo=dart">
  <img alt="Status: active development" src="https://img.shields.io/badge/status-active%20development-16866B">
</p>

<p align="center">
  <a href="#features">Features</a> ·
  <a href="#getting-started">Getting started</a> ·
  <a href="#documentation">Documentation</a> ·
  <a href="#license-and-attribution">License</a>
</p>

![MBSketch desktop editor](docs/images/editor-en.png)
<p align="center"><em>Actual macOS editor capture with editable artwork and timeline.</em></p>

![Actual default Dash and Flutter drawing animation](docs/images/default-demo.gif)
<p align="center"><em>Preview from an actual 1080p export. The original vectors remain separate editable layers.</em></p>

<div dir="rtl">

**MBSketch** محرر لعمل فيديوهات الرسم على السبورة، بواجهة تدعم العربية والإنجليزية. أضف الرسومات والنصوص، رتّب العناصر والمشاهد، واضبط حركة اليد والكاميرا والصوت، ثم صدّر الفيديو أو إطارات شفافة لاستخدامها في المونتاج.

</div>

## Features

| Create | Animate | Deliver |
| --- | --- | --- |
| SVG artwork and editable vector text | Hand-drawn reveals and drawing order | H.264 MP4 with audio |
| Arabic shaping and RTL/LTR layouts | Scene and layer timelines | Transparent ProRes 4444 MOV |
| Reusable artwork and scene libraries | Camera moves and focus effects | Lossless PNG frame sequences |
| Undo/Redo and portable projects | Narration, writing sounds and timing | Shared preview/export renderer |

- **Local editing and rendering.** Core artwork, project editing, playback and export run locally.
- **Editable projects.** Preserve scenes, layers, timing, source artwork and supported legacy data in `.mbsketch` files.
- **Bilingual workspace.** Arabic/English interface, RTL/LTR text, responsive layouts and light/dark themes.
- **Optional AI workflows.** Script and reference-assisted design require a compatible provider/account and consume its allowance. No credentials or subscription are included.
- **Experimental tools.** Video annotation, tracking and narration synchronization are available for supported native configurations.
- **Editable Flutter starter.** The default demo and the first built-in scene template contain separate Dash and Flutter logo layers; both original vector assets are also available in the graphics library.
- **Videos without an added personal logo.** Preview and export do not automatically add an owner signature, including when opening older watermark settings. The optional logo setting applies only to saved snapshots.

## A look inside

![Arabic MBSketch workspace](docs/images/editor-ar.png)
<p align="center"><em>Arabic desktop workspace. Artwork text remains independently editable.</em></p>

<details>
<summary><strong>Layers and drawing controls</strong></summary>

![Layers panel](docs/images/layers-panel.png)

This panel image is an automated UI reference fixture; the editor images above are native application captures.

</details>

## Getting started

### Requirements

- Flutter **3.47.9** with Dart **3.13.7** is the local validation toolchain. Check `pubspec.yaml` before using a different SDK.
- Platform tooling for your target; macOS builds require Xcode and its command-line tools.
- For native helper builds and export integration tests: **CMake**, **FFmpeg** and **FFprobe**.
- **Node.js** on `PATH` for the bundled Web Arabic/HarfBuzz regression check.
- The first macOS helper build downloads a pinned OpenCV source tree. Allow network access, disk space and build time.

On macOS, install the additional build/test tools if needed:

```sh
brew install cmake ffmpeg node
```

### Run the editor

```sh
git clone https://github.com/Eng-MahmoudBasuony/MBSketch-public.git
cd MBSketch-public
flutter pub get
flutter run -d macos
```

Open the seeded demo:

```sh
flutter run -d macos --dart-define=DEMO=true
```

For the browser target:

```sh
flutter run -d chrome
```

npm is needed when rebuilding the vendored web encoder with `tool/web_encoder/vendor.sh`; Node.js is also used by the Web Arabic shaping regression check.

### Create your first animation

1. Create a project or open the demo.
2. Add SVG artwork or text, then arrange the scene and its layers.
3. Set drawing order, durations, hand appearance and camera moves.
4. Add narration or writing sounds and preview the timing.
5. Save the editable project, then export the delivery format you need.

## Export formats

| Format | Video / audio | Transparency | Notes |
| --- | --- | --- | --- |
| MP4 | H.264 + AAC | No | General video delivery; native and web encoding paths |
| MOV | ProRes 4444 + PCM | Yes | Native encoder path; useful for compositing |
| PNG ZIP | Lossless frames | Yes | Image sequence without audio |

The preview and exports share Dart geometry and timeline calculations. PNG archives and browser staging have a **256 MB memory guard**. Native video delivery uses an owned encoded file and copies it to the selected destination without loading the complete encoded file into Dart memory. Rendering and encoding still require memory; this does not remove codec or large-frame resource costs.

See [video sizes, frame rates and ProRes](docs/VIDEO_FORMATS.md) for delivery settings.

## Platform status

macOS is the primary local validation target. Flutter target folders exist for Windows, Linux, Android, iOS and Web; their presence does not establish complete runtime or device parity.

| Target | Validation scope |
| --- | --- |
| macOS | Primary native build, editor and export validation |
| Web | Separate release build and browser rendering checks |
| Windows / Linux | Additional native build and runtime verification required |
| Android / iOS | Physical-device, permissions and platform-specific delivery checks required |

## Development and validation

```sh
flutter analyze
python3 tool/sync_releases.py --check
python3 tool/regression/check.py
flutter test --concurrency=1 --dart-define=NATIVE_EXPORT_TEST=true
flutter build macos --release
flutter build web --release --no-web-resources-cdn
```

Native integration tests use installed `ffmpeg` and `ffprobe`. **Do not enable `NATIVE_EXPORT_TEST` in a distributed application build.** Optional account/device-dependent review probes require their documented prerequisites.

Existing pixel references are preserved during ordinary fixes. Changes to rendering, timing or persistence require the relevant regression contracts and actual output checks.

## Documentation

- [Architecture and rendering engine](docs/ARCHITECTURE.md)
- [Quality review and regression register](docs/publication/quality-review.md)
- [Measured native export delivery](docs/publication/export-delivery-validation.md)
- [Video formats and transparent export](docs/VIDEO_FORMATS.md)
- [Regression protection](docs/quality/regression-protection.md)
- [Release workflow](docs/RELEASING.md)
- [Publication review and scope](docs/publication/review-2026-11-27.md)

## Known limitations

- Exact pixel parity with the original reference implementation has not been established; rasterization and font metrics can differ across rendering backends.
- Full Windows/Linux and physical mobile-device coverage remains open.
- Long-export cancellation, Final Cut compositing and large-project resource behavior need representative validation on the intended machine.
- Export encoding/delivery is coordinated by a separately owned session. Other editor composition boundaries can be extracted incrementally when there is a concrete benefit, preserving document data, Undo/Redo and shared preview/export behavior.

See the [compatibility backlog](docs/REMAINING_PARITY.md). Experimental and unverified behavior is documented without claiming production readiness for every target.

## Project maintenance

MBSketch is independently maintained and is currently not accepting external pull requests. Thanks for taking an interest in the project. You're welcome to explore the source, try the editor, and build on the code in your own fork under the project's license.

<div dir="rtl">

أدير تطوير MBSketch بشكل مستقل، ولا أستقبل طلبات الدمج الخارجية حاليًا. شكرًا لاهتمامكم بالمشروع. يمكنكم الاطّلاع على الكود وتجربة المحرر وتطوير نسخكم الخاصة وفقًا لترخيص المشروع.

</div>

## License and attribution

MBSketch is distributed under **[AGPL-3.0](LICENSE)**. Required upstream source and asset attribution is retained in [third-party notices](docs/THIRD_PARTY.md) and the [reference manifest](docs/reference_manifest.json).

Permission for owner-supplied assets is recorded in [ASSET_PERMISSIONS.md](ASSET_PERMISSIONS.md). Fonts, native helpers and vendored runtimes retain their respective licenses. Third-party trademark rights are not transferred with this source.

Compiled application redistribution has additional source/notice requirements described in the third-party documentation. This repository publishes source code; it does not include account credentials, private user projects or private Git history.
