# Selected-layer navigation: bounded native Profile protocol

Reference `424cffc`, production candidate `0d76705`. Generated 300-layer QA fixture SHA-256 `c6f80c8f6688c5c847d7f6367e018702e74c09fb7065f18fe3bf48eb0a458bc0`.

Independent reviewer requested this proportional gate because navigation adds a controller, mounted row identities and measured traversal. It is not a repeat of the rejected ZIP experiment or a claim of reduced memory.

## Frozen comparison

Prepare clean Git archives with `tool/profiling/prepare_layer_reveal.py`; it changes only the isolated entrypoint, QA assets/dependencies, identity and a read-only native status channel. Each app has a unique container, contained support/temporary paths, empty in-memory preferences and the real original EditorWindow. A single QA-native activation request occurs before the scenario, with UTC/count recorded. It never restores field focus, repeats activation, changes system settings or reads user projects. Actual native active/key checks at both ends of a three-second wait are required before starting; this does not establish continuous stability during that initial wait. The failed readiness attempts remain separate.

After compilation and all other tests/builds stop, run two independent pairs in alternating order R1/C1/C2/R2. Each is a fresh process, same compiled fixture/harness, native screen, actual content size/DPR, locale/theme and device conditions. Preserve every failed attempt separately; no silent retry. Stop on shared device-condition failure.

Each process performs three cycles: seed the generated recent project, mount actual application, open through the real recent-project consumer, await ready/artwork, idle three seconds; manually animate the actual list first/middle/last/first three times, edit the existing delay input and Undo; unmount and await the exact artwork/audio/startup-audio disposal Futures captured from the original EditorWindow lifecycle calls in the isolated QA copy. No duplicate disposal is invoked. The capture list is limited to three Futures per mounted State; the preparer verifies that reversing instrumentation restores the original source exactly. Record post-dispose while helper references still exist, then let the helper return, wait ten seconds and record after dropping its editor/controller/widget references. The generated immutable input project remains a required fixture in both versions.

Collect bounded 1-ms build/raster histograms, maxima and counts above the actual FlutterView display.refreshRate frame budget. These are work-duration exceedances, not an asserted count of compositor-dropped frames. No timing lists or reports accumulate inside the measured application. Record timing boundaries and reject empty frame windows; the 300-ms batch-drain captures received batches and does not prove that every submitted frame has arrived. VM allocation-profile requests and forced GC occur only outside timed interaction phases; retain only usage scalars and selected owner counts. The harness waits for native foreground, samples it every 200 ms and fails on loss.

An external sampler streams whole-process RSS to disk every 100 ms after its readiness PID appears. The sampled peak is a lower bound; it cannot resolve briefer peaks or establish total launch peak. Distinguish main-isolate live Dart heap/external usage from process RSS; VM sampling does not establish all-isolate Dart totals; do not attribute RSS to a leak or allocator without retained-object evidence. The benchmark does not establish cold project-open or all-device performance.

Run candidate-only automatic navigation separately, so its added interactions do not confound shared retention cycles. Record actual canvas click to rendered header plus timing-band visibility, total elapsed time and layout polls for first/middle/last. Keep canvas focus. The 220-ms animation constant does not bound complete lazy-list navigation.

## Acceptance established before measurement

The shared scenario must preserve edits/Undo, actual list geometry and device conditions. Evaluate differences against independent-run spread and cycle trajectories, not literal equality or a single favorable sample. Controller/row owners must disappear after unmount and dropped references, with no new repeated growth attributable to navigation. A clear repeated increase beyond reference variation or accumulating post-cleanup difference remains blocking for explanation even if its cause is unknown.

Automatic navigation must reach the exact editing entry, preserve focus and agree with latest/manual-cancellation behavior already covered by regression tests. Representative 300-layer latency exceeding roughly one second or visible oscillation triggers review before claiming quick navigation; this is a diagnostic trigger, not an invented memory limit. No quality/scale reduction is allowed to improve results.

Native functional QA is a separate session from this measurement. Other platforms, constrained devices, unusually clustered item heights and long sessions remain separate validation limits.

## Preserved readiness attempts

`profile-r1` stopped before environment/consumer readiness with insufficient diagnostic checkpoints; no performance comparison was made. `profile-readiness6` subsequently proved responsive native status and first pump, but reported active/key false throughout the bounded wait. Raising/clicking through computer-use did not change the native flags in this attempt; its cause is not attributed to the tool or production. The terminal foreground-readiness failure is preserved. Reviewer approved the single initial QA activation above. Preparations 7/8 are distinct archives; version 7 was not launched or used for measurement.

Finder launch alone reached active=true but key=false in attempt 10. Selecting the actual QA window from its native Window menu established active/key and started attempt 11. That attempt then exposed a harness error: a second startup-audio disposal raced the original lifecycle. It is invalid as a comparison and retained unchanged. The QA correction observes original disposal Futures rather than invoking disposal again; production is unchanged. Same Finder/window selection sequence is required for both versions.

## Completed matched Profile group

Fresh processes, order R1/C1/C2/R2, three cycles each. Reference `424cffc`, candidate `0d76705`. The same frozen harness/fixture and QA teardown instrumentation were used. Native content viewport **1360×818**, **DPR 2**, Built-in Retina Display, actual Flutter display refresh **120 Hz**, thermal state 0. Native active/key and geometry were guarded throughout; final guard waits its in-flight check. No build, tests or manual inspection ran during measured scenarios. Finder opened each immutable launch bundle; its native Window command selected the QA window before timed work. Preparations and rejected readiness attempts are retained separately and not mixed into this group.

| Run | RSS p50 MiB | RSS p90 MiB | Sampled RSS peak MiB | Post-drop main heap, cycles 1/2/3 MiB | Shared work, cycles 1/2/3 ms |
|---|---:|---:|---:|---|---|
| R1 | 432.97 | 442.41 | 549.22 | 24.840 / 24.902 / 24.991 | 4991 / 5066 / 5086 |
| C1 | 435.98 | 455.89 | 542.28 | 25.021 / 25.082 / 25.154 | 4931 / 5060 / 5060 |
| C2 | 412.02 | 421.09 | 525.63 | 25.052 / 25.073 / 25.082 | 4975 / 4908 / 4898 |
| R2 | 417.08 | 431.03 | 531.19 | 24.926 / 24.957 / 24.878 | 5073 / 5086 / 5012 |

RSS is sampled from readiness through completion, including mount/use/dispose/drop observations. p50/p90 are nearest-rank distributions. They include the protocol's waiting phases; they are not a full cold-start benchmark. C1 p90 was 13.48 MiB above R1, while C2 was 9.94 MiB below R2. Peaks were lower in both candidate runs, but two pairs do **not** establish a RAM improvement. There is no repeated RSS increase in this group. Post-drop last-two-second RSS means by cycle were R1 410.7/438.9/439.9, C1 413.5/456.3/444.7, C2 410.2/419.1/420.6, R2 421.7/431.7/419.6 MiB; the first-to-later rise is also present in the reference, not uniquely attributed to navigation.

The candidate's post-drop main-isolate heap was about 0.15–0.28 MiB higher, bounded across the three cycles. Cycle trajectories do not show additional accumulating growth relative to the reference in this short scenario. External usage after drop was **19,472 bytes in every cycle**, versus 28,560 during use. This does not quantify GPU memory separately or prove all native resources released immediately.

Both versions retained **15 ScrollController objects after direct tool references were dropped**. Candidate retained one disposed list State/intent and two list widgets; mounted row widgets/States, proxy lifetimes and target objects were zero. These counts stayed bounded at the same values in each cycle. The retaining paths and cause of the residual owners are unknown; no evidence establishes that they belong only to QA. Thus the original protocol's hoped-for disappearance of every owner was **not established**; dropping the helper's references did not prove the entire editor graph collectible. We report disposed resources and bounded owner trajectories, not complete object release or absence of all leaks. No cache/disposal policy was changed to improve these numbers.

| Run | Frames received | Build p90 bin ms | Build p99 bin ms | Max build ms | Build work >8.33ms | Raster p90 bin ms | Max raster ms | Raster work >8.33ms |
|---|---:|---|---|---:|---:|---|---:|---:|
| R1 | 1096 | 8–9 | 82–83 | 150.45 | 108 | 3–4 | 11.74 | 1 |
| C1 | 1088 | 8–9 | 79–80 | 153.13 | 112 | 3–4 | 6.04 | 0 |
| C2 | 1090 | 8–9 | 65–66 | 124.04 | 103 | 3–4 | 6.50 | 0 |
| R2 | 1104 | 8–9 | 70–71 | 145.63 | 114 | 3–4 | 6.04 | 0 |

Build p50 was 0–1ms and raster p99 4–5ms in every run. Histograms are bounded 1-ms bins (100th bin aggregates ≥100ms); exact maxima are separate. Existing long build outliers are not hidden by p90. C1's worst build slightly exceeded R1, while C2 was lower than R2; the matched repeated scenario does not show a consistent worsening. No general speed improvement is claimed. Work-budget exceedances are not compositor-dropped-frame counts; no claim that all 120-Hz deadlines are met.

Separate candidate automatic scenario: actual canvas click to fully rendered header plus timing band took **871.03 / 607.16 / 616.06 ms** for bottom/middle/top targets, 18 layout polls each; canvas focus was preserved. These are one bounded sequence of three distant arrivals, including lazy construction/rendering and test polling, not a universal latency guarantee. They are below the predeclared one-second review trigger, but exceed the 220-ms initial animation duration and must not be advertised as 220-ms end-to-end arrival.

Raw matched reports/RSS and frozen manifests: [durable evidence](evidence/selected-layer-reveal/profile-comparison12.json), alongside `profile-shared12-*-profile.jsonl` and `profile-shared12-*-rss.jsonl`. Two independent pairs, one screen/platform and three-cycle sessions limit confidence. Constrained hardware, Web/Windows/mobile, prolonged use and unusually clustered/extreme-height lists remain unmeasured. The result supports a bounded no-material-repeated-regression judgment; Independent reviewer re-derived the raw comparison and accepted the bounded no-material-repeated-regression gate, explicitly leaving unexplained residual retention and long-session/platform limits open.
