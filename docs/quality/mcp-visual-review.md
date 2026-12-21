# Visual review of the FTP explainer

The same four-scene, bilingual cartoon was exported before and after one
approved repair round using a macOS Flutter test editor, the Codex desktop
adapter and native FFmpeg. The original preflight had zero warnings.

| Planned step | Evidence |
| --- | --- |
| Select meaningful frames | The first overview returned 21 images across four scenes. Portrait Cartoon and square Neon tests exercised event pagination and PNG dimensions. |
| Inspect actual images | At 23.63, 45.77 and 65.57 seconds the camera cropped the laptop and server. The assistant reviewed images supplied by MCP. |
| Diagnose the cause | All three findings cited a returned frame and laptop layer. The images showed the issue during the camera move while the completed wide views were intact. |
| Propose bounded repairs | Three generated camera moves were widened. Audio, script, layer placement, ordering, animation clocks and scene lengths were unchanged. |
| Compare and decide | All three pairs were inspected. The follow-up in Codex inspected all 20 overview frames and three extra frames near STOR. It returned no findings. A separate pass noted a brief drop in contrast behind STOR at 24.47 seconds. No safe second change was found. Rejection and Undo were tested separately. |
| Display the result | A new Codex Desktop conversation displayed the original card and confirmed application. The previous conversation still exposed 28 tools. Installed Claude and Cursor adapters returned matching comparison images. Their native chat presentation remains unconfirmed. The [Arabic example](../examples/mcp-review/ftp-review.png) renders the real proposal in a browser test host. |
| Verify the MP4 | Both exports contained 2,326 frames at 30 fps and 1920 × 1080. The verifier compared 24 renders and checked all 12 clips. Encoded AAC payload hashes matched. The lowest independent clip correlation was 0.99959. |
| Check regressions and cost | After reopening the final project, verification alone took 1.098 seconds on this machine. Separate 250 ms shifts to audio samples and video timestamps triggered distinct warnings. |

The visual review covers selected moments. Grayscale comparisons can miss small
changes or color errors. Audio alignment checks cannot assess pronunciation.
No separate vision service is bundled. The Arabic [demonstration](../examples/mcp-review/ftp-comparison.mp4?raw=true)
uses the original and repaired exports and a synthetic Majed voice.

## Reinspection after approval

The original chat run continued on a user prompt. The updated card can request
a fresh review on acceptance using the host message channel. A browser test
verified one request for the new proposal and none on rejection. Hosts without
messaging receive context when supported or an ID for manual continuation.
Requesting review does not grant permission to apply another edit or export.

## Reproduce the checks

Run the MCP compatibility contract and the narrated verification fixture.
The fixture JSON must contain the local video and editable project paths
returned by `get_export_result`. Keep that file out of source control.

```sh
python3 tool/regression/check.py --run --contract mcp-tool-compatibility
flutter test --no-pub --dart-define=NATIVE_EXPORT_TEST=true \
  --dart-define=VERIFY_NARRATED_EXPORT=/absolute/path/to/export.json \
  test/automation/contracts/export_verification_test.dart
```

For additional topics see the [blind video validation protocol](blind-video-validation.md).
