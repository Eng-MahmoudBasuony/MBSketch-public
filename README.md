<p align="center">
  <img src="assets/branding/mbsketch-symbol.png" width="160" alt="MBSketch logo">
</p>

<h1 align="center">MBSketch</h1>

<p align="center"><strong>A Flutter editor for creating editable whiteboard animations.</strong></p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-AGPL--3.0-blue" alt="License: AGPL-3.0"></a>
  <a href="https://github.com/Eng-MahmoudBasuony/MBSketch-public/releases/latest"><img src="https://img.shields.io/github/v/release/Eng-MahmoudBasuony/MBSketch-public?label=source%20release" alt="Latest source release"></a>
</p>

<p align="center">
  <a href="#see-mbsketch-in-action">Demo</a> ·
  <a href="#getting-started">Getting Started</a> ·
  <a href="#how-to-use">How to Use</a> ·
  <a href="#prepare-svg-artwork">SVG Guide</a> ·
  <a href="#development">Development</a> ·
  <a href="#maintenance-and-license">License</a>
</p>

## See MBSketch in action

![A black fineliner draws an isometric explanation of flutter pub get](docs/examples/flutter-pub-get/flutter-pub-get.gif)

[Watch the 1080p MP4](docs/examples/flutter-pub-get/flutter-pub-get.mp4?raw=true) · [Download the editable project](docs/examples/flutter-pub-get/flutter-pub-get.mbsketch?raw=true)

This MBSketch export shows how Pub reads dependency constraints, resolves compatible versions, and records the result in the lockfile. The downloadable project includes the editable artwork, text, drawing timing, and camera moves. See the [Pub command reference](https://dart.dev/tools/pub/cmd/pub-get) for details, including how existing locked versions are reused.

![The same Pub project open in the MBSketch editor](docs/examples/flutter-pub-get/editor.png)

### Made with MBSketch

Mahmoud Basuony created this video in MBSketch, using the editor’s Codex-connected image generation feature to create illustrations for the project. [Watch on YouTube](https://www.youtube.com/watch?v=HVDiug3OUhI&list=PLCDDayZXgZwc).

## Key Features

- **Editable scenes and layers.** Arrange SVG artwork and text in scenes, then save the project as a `.mbsketch` file for later editing.
- **Drawing animation.** Control the drawing order and duration of each layer, with an optional hand animation.
- **Camera and audio timeline.** Set camera moves and align narration and background audio with the animation.
- **Reusable artwork and templates.** Save graphics and scene templates in the library for use across projects.
- **Bidirectional text.** Compose Arabic and English text with right-to-left and left-to-right layouts.
- **Video and frame export.** Export H.264 MP4 with audio, transparent ProRes 4444 MOV through the native exporter, or a PNG frame sequence.

## Getting Started

### Platform Support

[GitHub Releases](https://github.com/Eng-MahmoudBasuony/MBSketch-public/releases) provides source archives. To try the editor, download the source and build or run it locally with Flutter.

| Platform | Status | Scope |
| --- | --- | --- |
| macOS | ✅ Tested | Editor, release build, and native export. |
| Web | ✅ Tested in Chrome | Release build and browser checks. Transparent ProRes MOV export requires the native encoder. |
| Windows and Linux | 🧪 Local evaluation | Editor, audio, file dialogs, and export still need platform testing. |
| Android and iOS | 🧪 Local evaluation | Touch, permissions, and file delivery still need physical-device testing. A physical iPhone requires signing in Xcode. |

See the [installation guide](docs/INSTALLATION.md) for setup and commands for each platform.

### Building from Source

On macOS, install Flutter 3.47.9, Xcode with its command-line tools, and CMake. The first native build downloads a pinned OpenCV source tree, so it requires an internet connection. FFmpeg and FFprobe are required for native export tests.

Install CMake with `brew install cmake`, then clone the repository and run the editor:

```sh
git clone https://github.com/Eng-MahmoudBasuony/MBSketch-public.git
cd MBSketch-public
flutter pub get
flutter run -d macos
```

To create a release build:

```sh
flutter build macos --release
```

The application bundle is written to `build/macos/Build/Products/Release/MBSketch.app`. To launch the included demo in development, use `flutter run -d macos --dart-define=DEMO=true`.

## How to Use

1. Create a project. Import an SVG or add artwork from the library, then place it on the canvas. Add text if needed.
2. Arrange the layers in drawing order and set their durations. Choose a drawing hand or add a camera move if the scene calls for one.
3. Add narration or background audio on the timeline, then play the preview to check the drawing order and timing.
4. Save the editable project as a `.mbsketch` file. Select **Export** and choose **MP4** to create a video with audio.

### Prepare SVG Artwork

For a clean pen animation, start with an SVG that contains real vector paths. An embedded PNG or JPEG has no vector strokes for the pen to follow.

- **Use one centerline path per continuous stroke.** Set `stroke` and `fill="none"` for line art. Expanding a stroke into a filled outline can make the pen trace both edges.
- **Plan the order and direction.** Arrange paths in drawing order while preserving visual stacking. Each path's starting point and direction affect pen movement. Import parts as separate SVGs when they need independent timing on the timeline.
- **Keep the file self-contained.** Use a valid `viewBox`, proportional dimensions, and explicit colors and stroke widths. Remove duplicate paths and stray points. Preview complex masks, filters, and shadows at the intended export size.
- **Treat text and color separately.** Convert text to paths if you need to preserve its exact appearance, or use an editable text layer. Font outlines trace around letters. Ordinary imported SVGs use the project pen while drawing and show their original colors when complete.

#### Example: A Single-Stroke Checkmark

[Download the example SVG](docs/examples/svg/single-stroke-checkmark.svg?raw=true), import it as one layer, and play the preview. The pen starts at the left, follows the corner, and finishes at the upper right without lifting.

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="160" height="120" viewBox="0 0 160 120">
  <path d="M24 61 L63 96 L137 23"
        fill="none" stroke="#087f84" stroke-width="6"
        stroke-linecap="round" stroke-linejoin="round"/>
</svg>
```

### Export

| Format | Output |
| --- | --- |
| MP4 | H.264 video with AAC audio |
| MOV | ProRes 4444 video with transparency and PCM audio, using the native exporter |
| PNG ZIP | Lossless image sequence with transparency |

See the [export settings](docs/VIDEO_FORMATS.md) for resolutions, frame rates, and codec options.

## Development

Run `flutter analyze` for static analysis and `flutter test` for the test suite. See the [regression guide](docs/quality/regression-protection.md) for native test flags and prerequisites, and the [architecture notes](docs/ARCHITECTURE.md) for how the editor and renderer fit together.

## Maintenance and license

MBSketch is independently maintained and currently does not accept external pull requests. Thanks for checking it out. You're welcome to try the editor, explore the code, and build on it in your own fork under the [AGPL-3.0 license](LICENSE). See the [third-party notices](docs/THIRD_PARTY.md) for component and asset licenses and attribution.
