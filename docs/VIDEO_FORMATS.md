# Project video formats — MBSketch 0.8.0

In **Project Settings**, choose a size preset or enter a custom width and height, then select the frame rate. Open **Editing & audio** to configure the MOV codec, audio, and timecode. Select **Apply** to save the settings or **Cancel** to keep the current values.

Output resolution is independent of drawing coordinates. Switching from HD to UHD at the same aspect ratio preserves relative element sizes and positions. Changing the aspect ratio changes the visible canvas area. Review the camera framing and composition before exporting.

| Setting | Supported |
| --- | --- |
| Dimensions | Custom even width/height, 64–8192 per side, at most 33,554,432 pixels; includes UHD 8K |
| Presets | YouTube HD/UHD, Shorts, Instagram/Facebook Reels and Stories, WhatsApp Status, 4:5 feed, square, HD 720p, DCI 2K/4K, 5K |
| Frame rate | 24000/1001, 24, 25, 30000/1001, 30, 50, 60000/1001, 60; progressive, square pixels |
| MOV | ProRes 422 LT / 422 / 422 HQ / 4444 / 4444 XQ, Uncompressed 10-bit 4:2:2 (v210); PCM 16-bit audio |
| Alpha | ProRes 4444 / 4444 XQ and PNG; incompatible MOV profiles are blocked |
| Color | MOV Rec.709 SDR conversion and retained container color tags; no HDR source pipeline |
| Audio | Mono/stereo; 44.1/48/96 kHz for MOV; AAC MP4 is limited to 44.1/48 kHz |
| Timecode | Non-drop-frame HH:MM:SS:FF, valid for selected rate; metadata offset, not inserted silence |
| PNG | Output dimensions and sample clock apply; numbered images contain no audio/timecode track |

The current native exporter platform availability remains unchanged. Browser MP4
uses the selected dimensions, rational rate and audio settings; browser ProRes
is unavailable. Browser encoding retains its existing 256 MB staging limit.
The project retains legacy 30 fps and dimensions when new fields are absent.
Scene frame rounding, completed final scene, transition samples, narration and
terminal hold all use the selected frame clock. The terminal hold is the nearest
whole-frame representation of 0.5 seconds.

96 kHz is an output resampling choice: the current mix graph runs at 48 kHz and
cannot restore source detail. ProRes profiles do not create higher source color
precision. No surround, interlaced/anamorphic, HDR, spatial/stereo 3D, 360-degree,
or Final Cut event/library management is implemented.
Social presets define composition sizes, not validation of every platform's
current upload/duration/advertising policy.

## Verification

- Encoded and ffprobe-checked 14 small real files: eight MP4 time bases and five
  ProRes profiles plus v210 at 30000/1001, exact frame count, 128×72, 01:00:00:00 timecode,
  mono audio at 44.1 kHz AAC / 96 kHz PCM, and MOV Rec.709 color tags.
- Encoder checks use local FFmpeg through NATIVE_EXPORT_TEST; bundled native
  FFmpeg and browser encoders are not exercised by these tests.
- Flutter regression checks cover legacy project JSON, resolution-independent
  geometry, all eight audio/video clocks, dimension/timecode validation, and
  Arabic/English layouts. Existing alpha export regression remains included.
- Full-resolution 4K/8K performance and import/playback in Final Cut itself are
  still unverified. An accepted codec/container does not prove visual parity.

Reproduce:

```sh
flutter test --dart-define=NATIVE_EXPORT_TEST=true
flutter analyze
flutter build macos --release
```

## Reference specifications

- [Apple: Final Cut project settings](https://support.apple.com/en-ie/guide/final-cut-pro/ver1b946a4ff/mac)
- [YouTube: recommended upload encoding](https://support.google.com/youtube/answer/1722171?hl=en-GB)
- [Meta: Instagram and Facebook Reels](https://www.facebook.com/business/ads/facebook-instagram-reels-ads)

Implementation: `domain/video_format.dart`, `ProjectSettings`,
`presentation/settings/video_settings_panel.dart`, `engine/export_timeline.dart`,
`engine/audio_timeline.dart` and the native/browser video encoders.

### Validation record for 0.8.0+65

213 Flutter tests passed with NATIVE_EXPORT_TEST=true; analyzer is clean;
macOS Release build succeeded (155.6 MB); release synchronization and
`git diff --check` passed. Arabic/English panel snapshots are retained under
`artifacts/video-settings-ar.png` and `artifacts/video-settings-en.png`.

Final Cut Pro Creator Studio 12.3 was available. A UI import attempt stopped
when computer-use reported user interaction with the app; no test library or
media import was confirmed. The existing user project was not edited by this
validation. Final Cut acceptance remains open.
