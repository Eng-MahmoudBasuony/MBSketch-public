# Native export delivery qualification

Measured on 2026-11-27 using a native Release probe on an Apple M4 Pro with
24 GB RAM. [Machine-readable results](export-delivery-results.json) retain the
actual values and scope qualifications. These are focused checks, not the final
candidate's complete release gate.

## Matched 256 MiB delivery workload

| Delivery route | Incremental peak RSS | Elapsed time | Saved content |
| --- | ---: | ---: | --- |
| Compatibility-style whole-file bytes | 608.8 MiB | 80.9 ms | SHA-256 match |
| File-backed streamed delivery | 8.6 MiB | 179.6 ms | SHA-256 match |

Each mode ran in a fresh process with identical deterministic content. RSS was
sampled every 10 ms, with an explicit sample after materialization. This is one
run per mode, includes native/Flutter/OS accounting, and measures delivery only.
It excludes rendering and encoding. The streamed route reduces memory in this
workload; this measurement does not establish faster rendering or copying.

## Actual encoder and sandbox save

- Six real bundled 1080p MOV cancellations completed at startup timing samples
  (0, 1, 5, 20 and 50 ms) and first frame progress. Every attempt reported
  `ExportCancelled` and left no owned session directory. Timing alone does not
  establish the exact FIFO state; separate real FIFO fixtures exercise delayed
  and waiting readers. Partial-frame decoder messages during cancellation are
  not treated as successful completed videos.
- The real macOS `NSSavePanel` saved a 3,748,645-byte 1080p ProRes MOV outside the
  app container. An independent host SHA-256 and byte-count check matched the
  encoded source. The native selected-file lease ended after delivery; the app
  did not retain broader grants merely to make the probe reopen that file.
- The sandbox export staging root was empty after delivery. Native copy
  contracts separately cover replacing an existing file, injected copy failure,
  owned/symlink destination rejection and post-commit cleanup warnings.
- MP4/MOV artifact-versus-compatibility tests compare decoded RGBA and PCM.
  Separate 1080p/4K artifact tests verify absence of personal video signatures.
  Test completion is recorded by the candidate's test gate, not inferred from
  these native measurements.

## Reproduce

Build `tool/profiling/export_delivery_probe.dart` with
`flutter build macos --release -t tool/profiling/export_delivery_probe.dart`.
Run fresh executable processes with `MBSKETCH_EXPORT_PROBE_MODE` set to `bytes`,
`file`, `cancel` or `picker`. Picker mode prints its source digest before the
sheet and a JSON result path after delivery. Select an isolated QA destination,
then run from the host:

```sh
python3 tool/profiling/verify_export_delivery.py PROBE_JSON VERIFIED_JSON
```

Picker output awaiting host verification is deliberately not a passing digest
claim. Mobile channel contracts and standalone Swift/Kotlin compilation are
separate from real Android/iOS document-provider qualification.
