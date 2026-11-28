# Included third-party material

- [OpenDoodler](https://github.com/Rsverma/OpenDoodler) by Rsverma (AGPL-3.0) is a Windows/WPF comparison reference. A comparison against revision `90b471d0df7034055c91f0ec263074e17b9743ad` found exact file matches for four hand images (`Cartoon.png`, `Dark-Skin.png`, `Light-Skin.png`, and `ScrapBook.png`) and five library graphics (`peep-43.svg`, `peep-61.svg`, `peep-64.svg`, `peep-102.svg`, and `undraw_love_is_in_the_air_4uud.svg`). The C# comparison tools also include matching copies of `CameraTransformMath.cs` and `ExportProgressMath.cs`. These matches document shared files, without assigning original authorship of each artwork. See [the comparison manifest](reference_manifest.json) and [the license](../LICENSE).
- Noto Sans Regular/Bold: notofonts/noto-fonts, SIL Open Font License 1.1, bundled assets/fonts/OFL.txt.
- FFmpeg WebAssembly core 0.12.10: @ffmpeg/core, GPL-2.0-or-later as declared by its package metadata. Upstream source/build recipes: https://github.com/ffmpegwasm/ffmpeg.wasm/tree/main/packages/core.
- FFmpeg WebAssembly wrapper 0.12.15: @ffmpeg/ffmpeg, MIT. Upstream: https://github.com/ffmpegwasm/ffmpeg.wasm.
- Exact web-runtime hashes, bundled license copies and matching source/build references: [FFmpeg WebAssembly source and notices](third_party/FFMPEG-WASM-SOURCE.md).
- Background presets adapted from Inkplainer-OS: Apache-2.0. [Attribution and changes](third_party/Inkplainer-NOTICE.md), [license](third_party/Inkplainer-LICENSE.txt).
- Native FFmpegKit: ffmpeg_kit_flutter_new 4.6.2 and its platform packages, including GPL codecs. Package metadata and upstream build/source links are retained by pub and pubspec.lock: https://pub.dev/packages/ffmpeg_kit_flutter_new.
- HarfBuzz for JavaScript 1.6.1: official `harfbuzzjs` JavaScript/WebAssembly distribution, MIT. Upstream: https://github.com/harfbuzz/harfbuzzjs. License retained in `docs/third_party/HARFBUZZJS-LICENSE.txt`.
- whisper.cpp v1.8.7: Apple Silicon static speech helpers, MIT. Pinned source, build recipe and executable hashes are retained in `assets/native_tools/whisper/provenance.json` and `tool/build_whisper_macos.py`; upstream license is bundled as `assets/native_tools/whisper/LICENSE`. The optional `large-v3-turbo-q5_0` model download derives from OpenAI Whisper (MIT), with its notice retained in `assets/native_tools/whisper/MODEL-LICENSE`. Model weights are not bundled in Git or the application.

This development checkout is not a completed third-party source redistribution bundle. Prepare corresponding native/wasm source and notices before distributing compiled applications. Flutter package licenses are also available through the Flutter license registry.

- Flutter logomark and Google Material Icons Dash: unchanged official vector artwork used as editable sample content. [Sources, hashes, licenses and trademark guidance](third_party/flutter-artwork.md).
