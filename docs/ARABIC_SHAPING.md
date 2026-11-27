# Arabic vector shaping — 0.7.34

Arabic text on native platforms and Web is shaped with HarfBuzz before paths are constructed. The same `ArtworkStore` result drives the composer preview, canvas, stroke/hand animation and export. English-only text with the existing default font retains its previous geometry pipeline.

The original OpenDoodler uses WPF `FormattedText.BuildGeometry` in `Utils/GeometryHelper.cs`. This delegates joining, ligatures and mark placement to the platform text engine. Simply mapping Unicode to glyph outlines, as the old Flutter renderer did, omits those steps. HarfBuzz provides the equivalent shaping stage, without a Windows dependency. It applies the font's GSUB/GPOS tables and extracts the actual glyph outlines via draw callbacks.

- Native library: `harfbuzz_ffi` 0.5.0, compiled/bundled by its Dart native-assets build hook. [Package](https://pub.dev/packages/harfbuzz_ffi), [HarfBuzz shaping/rendering](https://harfbuzz.github.io/glyphs-and-rendering.html).
- Web library: official `harfbuzzjs` 1.6.1, bundled locally as JavaScript plus a 417 KB WebAssembly module. It returns glyph IDs, clusters, advances, offsets and Bezier outline commands through `mb_harfbuzz_bridge.js`; the app does not fetch a CDN at runtime. Its MIT license is retained in `docs/third_party/HARFBUZZJS-LICENSE.txt`.
- Bundled Arabic font: Noto Sans Arabic, variable weight selected per format run. Explicit imported font bytes remain the source when present. Missing glyphs/font families are reported; no WPF pixel-equivalence claim is made.
- Paragraph direction uses the first strong character, independent of interface locale. Flutter paragraph layout determines directional runs; HarfBuzz receives their logical UTF-16 spans with surrounding context. Visual placement and logical stroke order are separate. Arabic lines align right; English-first lines align left.
- Font faces, buffers, callback handles and temporary native allocations are disposed after shaping. The normal artwork cache avoids re-shaping during playback/export.
- Existing project text and embedded font fields remain unchanged; no destructive project migration occurs.

## Platform scope

The native backend targets macOS, iOS, Android, Windows and Linux. Web uses the conditional `shaped_text_web.dart` backend and local HarfBuzz WebAssembly files. Physical Windows/Linux/Android/iOS runtime comparisons remain outstanding, and WPF font-metric/pixel equivalence still requires captured reference frames.

## Validation

Focused tests cover joining versus ZWNJ, actual bold outlines, first-strong direction with Arabic/Western numbers, invalid embedded fonts, right-side first strokes, shared preview/renderer geometry and mixed Arabic/English/diacritics. An Arabic transparent ProRes export smoke test writes `artifacts/arabic-transparent.mov` and extracts a frame. Visual fixtures are generated from real paths, not a separate UI text renderer.

WPF frame-by-frame and full Unicode bidi conformance comparisons are not yet completed. Highly unusual nested bidi controls and fonts with very large mark extents require additional fixtures; this change does not claim identical WPF typography for every font/script.

Validation result (2026-09-10): 113 tests passed; the strengthened ProRes test additionally compared its decoded frame against the renderer at the same `ExportSample` (over 99% ink-mask overlap and mean alpha error below 1/255). The source-compatible last-sample hold policy was retained. Analyzer clean. macOS Release, Android Debug and unsigned iOS Release builds succeeded with bundled HarfBuzz; Web Release builds with its explicit legacy fallback. Desktop native-library execution was verified by Flutter tests; device UI testing and Windows/Linux builds were not performed.

Web validation (2026-09-11): the bundled module shaped joined and ZWNJ-separated Arabic into different widths, returned non-empty vector commands, and produced different regular/bold outlines. Flutter Web Release compiled successfully. A locally served Release build rendered mixed Arabic/English with diacritics in the actual text dialog and canvas with no browser warning/error logs. This verifies the browser backend used by MBSketch; it is not a WPF pixel-equivalence claim.

First-strong direction uses generated Unicode 17.0.0 `DerivedBidiClass` strong ranges, including default ranges and isolate skipping, instead of approximate block regexes. Source: https://www.unicode.org/Public/17.0.0/ucd/extracted/DerivedBidiClass.txt; license retained under `docs/third_party/UNICODE-LICENSE.txt`.
