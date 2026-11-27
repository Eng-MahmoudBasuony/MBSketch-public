# Original camera math reference

`original/CameraTransformMath.cs` is an unmodified copy from the user's OpenDoodler source at `src/OpenBoardAnim.Utilities/CameraTransformMath.cs`. Its SHA-256 is recorded in the generated fixture and checked by the Flutter test; the original license is alongside it. The generator actually compiles and calls this C# code, then applies SceneTimelineEngine's linear endpoint interpolation.

With .NET 8 SDK available, from the MBSketch root:

```sh
dotnet run --project tool/reference_camera -- tool/reference_camera/original/CameraTransformMath.cs test/reference/camera_math.json
flutter test test/camera_original_reference_test.dart
```

The locally provisioned SDK is under `artifacts/dotnet-sdk` and is not required to run Flutter tests. To regenerate locally, substitute `artifacts/dotnet-sdk/dotnet` for `dotnet`; set DOTNET_CLI_HOME to the repository's artifacts/dotnet-home and DOTNET_CLI_TELEMETRY_OPTOUT=1 if desired.

640 reference cases cover four viewports, four zoom values, four easing modes and ten fractions. Flutter output is compared at absolute tolerance 1e-9. This validates numeric camera math, not WPF rasterization, stroke flattening, fonts, full-video output or runtime performance. Before-start scene selection is tested separately: negative utility fractions clamp to the start transform while a scene camera remains identity until its start.

The generator also writes `test/reference/export_frames.json`: 360 cases at the immediately preceding/exact/immediately following double values around 120 half-frame boundaries at 30 fps. These execute .NET Math.Round using the formula in ExportRenderHandler.cs (RenderSceneAsync/RenderTransitionAsync), rather than compiling the WPF export handler itself. Flutter verifies scene/transition counts, the final sampled scene time and 15 hidden-hand hold frames. Regenerate both fixtures with the command above.

`original/ExportProgressMath.cs` is also copied unchanged from the same source utility project. The generator calls its BuildTrimArgs directly for `test/reference/audio_trim.json`. Run `flutter test test/audio_original_reference_test.dart --dart-define=NATIVE_EXPORT_TEST=true` with FFmpeg on PATH to compare original input trims against Flutter's actual audio filter output byte for byte. Cases are single-track and non-looped; mixing normalization and looping are outside this test.
