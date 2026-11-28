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
  <a href="#key-features">Key Features</a> ·
  <a href="#how-to-use">How to Use</a> ·
  <a href="#platform-support">Platform Support</a> ·
  <a href="#building-from-source">Building from Source</a> ·
  <a href="#export">Export</a> ·
  <a href="#development">Development</a> ·
  <a href="#maintenance-and-license">License</a>
</p>

Arrange SVG artwork and text in scenes, control the drawing order and camera, and export a video with narration. Save the editable project as a `.mbsketch` file.

![MBSketch editor on macOS](docs/images/editor-en.png)

## Key Features

- **Editable scenes and layers.** Arrange SVG artwork and text in scenes, then save the project as a `.mbsketch` file for later editing.
- **Drawing animation.** Control the drawing order and duration of each layer, with an optional hand animation.
- **Camera and audio timeline.** Set camera moves and align narration and background audio with the animation.
- **Reusable artwork and templates.** Save graphics and scene templates in the library for use across projects.
- **Bidirectional text.** Compose Arabic and English text with right-to-left and left-to-right layouts.
- **Video and frame export.** Export H.264 MP4 with audio, transparent ProRes 4444 MOV through the native exporter, or a PNG frame sequence.

![Dash and the Flutter logo drawn in an exported animation](docs/images/default-demo.gif)

## How to Use

1. Create a project. Import an SVG or add artwork from the library, then place it on the canvas. Add text if needed.
2. Arrange the layers in drawing order and set their durations. Choose a drawing hand or add a camera move if the scene calls for one.
3. Add narration or background audio on the timeline, then play the preview to check the drawing order and timing.
4. Save the editable project as a `.mbsketch` file. Select **Export** and choose **MP4** to create a video with audio.

## Platform Support

[GitHub Releases](https://github.com/Eng-MahmoudBasuony/MBSketch-public/releases) provides source archives. To try the editor, download the source and build or run it locally with Flutter.

| Platform | What has been verified |
| --- | --- |
| macOS | Primary platform for editor, release build, and native export testing. |
| Web | Release build and Chrome checks. ProRes MOV export requires the native encoder. |
| Windows and Linux | Source targets are available for local evaluation. Editor, audio, file dialogs, and export need platform testing. |
| Android and iOS | Source targets are available for device or emulator testing. Touch, permissions, and file delivery need physical-device testing. Running on an iPhone requires signing in Xcode. |

See the [installation guide](docs/INSTALLATION.md) for setup and commands for each platform.

## Building from Source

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

## Export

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
