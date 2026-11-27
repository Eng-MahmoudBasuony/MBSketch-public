# Graphic boundary performance — 2026-10-12

Internal behavior-preserving extraction, not a performance optimization. Profile
native production renderer on this Mac, actual Hosted geometry plus a 200-element
tiled detailed SVG load. Each process uses three alternating exit/no-exit trials
per size, 2s warmup, explicit GC outside measurement and 4s sampling. Two source
pairs used opposite launch order (candidate/reference then reference/candidate).
No builds or test suites ran during sampling. Each source uses the same private
saved project/preferences and benchmark. The pre-extraction reference was rebuilt
with the old inline Graphic and helpers; candidate source was restored exactly.

Median per-trial P95 in milliseconds (reference / candidate):

| Pair | Elements | Exit | Build | Raster |
|---|---|---|---|---|
| 1 | 20 | none | 0.470 / 0.648 | 2.324 / 3.225 |
| 1 | 20 | enabled | 0.437 / 0.536 | 2.236 / 2.436 |
| 1 | 200 | none | 0.561 / 0.789 | 2.459 / 2.326 |
| 1 | 200 | enabled | 0.655 / 0.919 | 2.243 / 2.343 |
| 2 | 20 | none | 0.484 / 0.795 | 2.673 / 3.103 |
| 2 | 20 | enabled | 0.816 / 0.579 | 3.001 / 3.013 |
| 2 | 200 | none | 0.558 / 0.558 | 2.394 / 2.446 |
| 2 | 200 | enabled | 0.650 / 0.688 | 2.175 / 2.227 |

Across both sources/pairs, 23052 FrameTiming records: maximum build 1.560ms,
maximum raster 5.499ms; no stage exceeds 8.33ms (120Hz) or 16.67ms. This measures
build/raster stages, not hardware input-to-pixel latency or every dropped-vsync
cause. Repeat-pair build differences range from -0.237 to +0.311ms; raster from
+0.012 to +0.430ms. Initial pair also had +0.901ms raster difference for 20/no-exit.
Do not label these timings identical or claim a measured speed improvement.
No frame-budget regression was observed within this bounded workload.

Dart heap after GC is about 724MB decimal for both sources. Matched candidate
minus reference retained differences are 2.1–6.4KB across trials. Post-warmup heap
remains bounded across repeats. Candidate RSS median differences were about
27MB in pair 1 and 7–8MB in pair 2 against ~1.85–1.88GB total RSS; RSS includes
native/GPU/allocator pools and is not interchangeable with Dart retained heap.
These runs do not establish zero native allocation change or a long-session
leak guarantee. The earlier exit report's ~640MB heap used an older private-session
state and is not a matched baseline for this extraction; its exact extra-retention
cause remains unproved. No eviction or ownership policy was changed to mask it.

Raw four-process logs, per-process JSON, controlled render comparison and failed
historical PNG comparison remain in artifacts/graphic-refactor. The benchmark
keeps a full original window/project alive and prepares 200 detailed elements;
its total memory is not a normal editor memory target. Planning warm runs were
~50ms for 20 and ~0.5s for 200; cold preparation was ~3s, outside frame measurement.
No startup, timeline drag, keyboard, other-device or long-session acceptance is
inferred. The separately reported search Space/playback observation remains queued.
