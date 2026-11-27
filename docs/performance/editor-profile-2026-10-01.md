# Editor Profile audit — 2026-10-01

Native macOS Profile on this workstation; synthetic saved-project fixtures, not user documents. The reproducible isolated runner is documented in `tool/profiling/README.md`. No production rendering or cache optimization is included in this change.

## First run: saved-project loading

Initialization from mounting the full editor: 216 ms (excludes process/VM bootstrap). Open times include read, decode, production editor preparation and first painted ready state. The confirmation run additionally calls the production importer.

| Graphics / scenes | File size | Open until paint | Read | Decode |
|---|---:|---:|---:|---:|
| 22 / 1 | 112,685 bytes | 145.1 ms | 1.2 ms | 1.5 ms |
| 366 / 3 | 788,641 bytes | 1730.0 ms | 4.7 ms | 12.2 ms |
| 1510 / 5 | 2,598,531 bytes | 5374.3 ms | 12.9 ms | 35.5 ms |
| 306 / 3 | 2,872,861 bytes | 3356.5 ms | 14.4 ms | 16.9 ms |

## First run: frames

| Operation | Frames | Build p90 | Raster p90 | Build budget misses | Raster budget misses |
|---|---:|---:|---:|---:|---:|
| selection_drag_frames | 93 | 28.06 ms | 13.54 ms | 48 | 1 |
| zoom_frames | 89 | 1.81 ms | 13.00 ms | 0 | 1 |
| playback_frames | 183 | 26.99 ms | 12.69 ms | 180 | 2 |

## Memory and interpretation

Eight same-project reopen cycles took 35–45 ms. Main-isolate live heap remained about 49.3 MiB after GC. Eight distinct saved-project loads did not show monotonic retained growth: final heap about 40.5 MiB. RSS after GC stayed roughly 354–364 MiB during that phase; after editor disposal it fell to 303 MiB and the main heap to 18.1 MiB.

The last three distinct-project opens slowed to about 7 seconds versus about 1.7 seconds earlier. This is a measured slowdown, not evidence of a leak or a confirmed root cause. Dragging and previewing 122 visible graphics exceeded the 60 Hz build budget frequently. The existing whole-editor `setState` on playback ticks is a candidate for CPU profiling, not a proven sole cause. Reading/decoding accounts for little of large-project open time; artwork preparation needs a separate CPU trace.

These measurements establish bounded retained memory only for the tested sessions. RSS includes native/GPU allocations and allocator pools. Main-isolate heap sampling excludes worker heaps. Test harness overhead, explicit boundary GC, system load and thermal state affect timings. Export, external linked media, arbitrary projects and long-running leak absence remain unverified. Raw local reports are in `artifacts/profiling/`, deliberately excluded from Git.

## Confirmation run: production import path

The second native run used `importProject`, including its backwards-compatible migration logic, then `EditorCubit.load`. Viewport: 2720 × 1714 physical pixels at device pixel ratio 2; macOS 27.0.1, 12 logical CPUs. Full editor initialization from mount was 243 ms.

| Graphics / scenes | Open until paint | Read | Import / decode |
|---|---:|---:|---:|
| 22 / 1 | 203.4 ms | 1.1 ms | 1.6 ms |
| 366 / 3 | 1715.2 ms | 4.6 ms | 15.3 ms |
| 1510 / 5 | 5369.9 ms | 12.9 ms | 37.3 ms |
| 306 / 3 | 3286.0 ms | 19.2 ms | 12.1 ms |

Same-project reopen remained 35–45 ms. Main-isolate heap stayed approximately 49.4 MiB (about 9 KiB difference across eight cycles, not a monotonic leak conclusion). Distinct-project RSS ranged 352–365 MiB, ending at 363 MiB. After editor disposal: RSS 305 MiB, main heap 18.1 MiB, external memory 256 bytes. These bounded samples do not establish an unbounded cache-growth guarantee.

| Operation | Frames | Build p90 | Raster p90 | Build misses | Raster misses |
|---|---:|---:|---:|---:|---:|
| selection_drag_frames | 92 | 29.02 ms | 13.64 ms | 48 | 4 |
| zoom_frames | 89 | 1.87 ms | 13.18 ms | 0 | 2 |
| playback_frames | 183 | 95.63 ms | 55.87 ms | 172 | 61 |

The slowdown after the fifth distinct project reproduced: first five about 1.69–1.70 seconds; final three 6.89–7.14 seconds. This deserves a dedicated cache/CPU trace. Playback varied substantially between the two runs (build p90 27 versus 96 ms); do not present a universal FPS number or a confirmed single cause. Both runs identify excessive frame work. The move-mode dismissal repair does not claim to fix these existing performance findings.
