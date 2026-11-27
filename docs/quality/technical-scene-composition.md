# Technical scene composition and visual qualification

The artwork change covers technical teaching-board composition, bounded speech-link
repair and structural-region guidance. A separate export transport fix below
addresses cancellation ownership. Existing documents, original recordings,
manual timing, drawing-order ownership and the preview/export engines remain the
compatibility baseline.

## Responsibility boundaries

- `TechnicalBoardComposer` borrows the artwork store. Its four private composition
  parts build ordinary graphics for file, code/output, device/detail and diagnostic
  boards. Measurement and shared surfaces stay in the builder; these parts do not
  own document state, persistence, history or inference.
- Source code remains editable text with exact indentation and one set of aligned
  line numbers. Layout measures complete paths and tabs. Reviewed dense file
  context has a 12px minimum at 480px; the existing wide source cases retain 14px.
  Unsupported layouts fail rather than truncate code or silently shrink it.
- Source highlights belong to their explanatory phrase groups. New annotation
  groups put the text endpoint before its highlight and connector. Committed
  graphic order and the existing single-pen scheduler remain authoritative.
- Dependency-phrase validation is a conservative zero-drawing-cost lower bound,
  not another scheduler. One actual AI repair may revise indexed reveal spans;
  it retains dependencies and emphasis. Manual/pinned timing, geometry-only
  reviews, cancellation and stale sessions keep their existing contracts.
- Director failures expose bounded synchronization diagnostics with blocking
  causes first. A scheduling contradiction is not evidence that the owner must
  approve a transcript or technical term.
- Region guidance includes complete structural shells and coherent overlapping
  relationships. Source ownership must not copy pale foreground lettering into
  an earlier containing surface. Existing manual masks and neutral reconstructed
  backing remain protected.
- Newly automatic image boards require complete independent physical teaching
  units, with connectors in clear margins outside borders and content. A borrowed
  visual reviewer checks the actual source and every proposed region before the
  document commit. Missing/duplicate identities, uncertainty, occluded frames or
  inseparable assemblies reject the attempt; native editable boards keep their
  exact-source checks. This is a model judgment, not proof of segmentation.
  Automatic production rejects an intact whole-board fallback. The shared
  integrity service and manual Reference Studio retain their existing recovery.

## Required evidence

The permanent gates are `technical-teaching-scenes`, `scene-narration-sync` and
`reference-context-isolation` in `tool/regression/contracts.json`. They cover
exact source text, connectors, distinct explanation windows, the captured ordering
counterexample, cancellation, manual timing, real-image foreground ownership and
intermediate shared-renderer frames.

Native qualification must separately demonstrate actual region and speech-model
responses, source fidelity, unchanged narration bytes/trims/order, timing,
save/reopen, Undo/Redo and a native MP4. A cached-material continuation is useful
for diagnosis but does not replace a fresh normal-UI production run. Record direct
appearances and low-confidence links rather than presenting every graphic as
independently drawn by pen.

Final-frame similarity does not prove correct intermediate reveals. In particular,
an arrow can occlude a card or folder in the approved source: separating its pixels
may expose a missing edge before the arrow appears. Do not extrapolate a backing
from a loose overlapping rectangle, lower the fidelity threshold or invent hidden
strokes. Prefer a coherent source element when independent separation cannot
retain a complete explanatory relationship; qualify its actual reveal timing.
Such a coherent assembly remains a limited manual fallback, not evidence of
independently staged automatic explanation. The recorded 10-part experiment
removed settled cuts but drew its main assembly in 4.5 seconds and exposed its
connector before the second endpoint during drawing; it was not accepted as the
requested final pen sequence.

A subsequent native export stalled with a sampled 19.8 GiB peak physical
footprint; a previously completed owned test process retained a 32.6 GiB peak.
Both are bounded observations, not an identified leak or proof that the changes
caused it. The completed process's retained vmmap sample attributes 30.1 GiB to
IOAccelerator graphics across 33,391 regions. This does not establish the cause of
the later 19.8 GiB stall. The existing FIFO consumer paused the frame source until
each write finished; do not attribute this pressure to unbounded `addStream`
buffering without retained-object evidence. The renderer is unchanged.

## Separate frame-pipe cancellation repair

The default Dart `FileMode.write` FIFO open keeps a reader as well as a writer.
A bounded OS probe reproduced a blocked write after the actual reader exited.
`transferEncodedFrames` instead owns a nonblocking write-only FIFO descriptor,
one 64 KiB native buffer and at most one borrowed frame. Missing readers and
full pipes yield to cancellation and encoder completion. Premature successful
completion rejects unfinished input; cleanup preserves the primary error and
stops only the owned encoder session. A pending native render releases its own
resource when it resolves; the transfer does not wait indefinitely for it.
No global signal handler, trust setting or copied native helper is introduced.

`export-frame-pipe-lifecycle` registers byte preservation, missing/full-pipe
cancellation and codec failures, real reader exit/EPIPE in a bounded subprocess,
pending-source cleanup and ordinary-file preservation. An independent Homebrew
FFmpeg smoke test encoded 30 synthetic 128x72 RGBA frames into a one-second MP4.
It does not exercise bundled FFmpegKit, native drawing, narration or UI playback.

The tiny matched transport probe measured three 2 MiB transfers per method after
warmup: median 2.042 ms for the former transport and 3.693 ms for the bounded
transport. Byte verification ran outside the timed reader acknowledgement.
This raw transfer slowdown is recorded, not accepted as equivalent native video
performance. Bounded copying and cooperative scheduling have a cost; representative
native throughput and graphical memory qualification remain open. This repair
does not claim to fix either observed large graphical footprint.

`tool/qa/run_bounded.py` is an external CLI test guard with explicit time, RSS and
sampled native-footprint limits and cleanup of owned descendants. It is not a
product memory fix or a guarantee for launchd-owned GUI applications. Archived
host-specific probes and their failed/passing evidence remain under
`artifacts/qa/technical-styles-next/stability`; permanent tests live in `test/`.

These changes run during preparation, not in playback callbacks. Focused tests or
a successful build are not matched performance measurements. Full sequential
native-enabled tests, macOS Release and final strict/deep signing checks remain
mandatory before a stable release. Use the existing verified bundled native
converter; stop on any operating-system security warning instead of changing
security settings or retrying a copied helper in the user container.

## 2026-10-17 qualification checkpoint

The bounded native cached-project export completed with bundled FFmpegKit at
1920x1080, 30 fps and 2,227 readable frames, retaining all three original recording
payloads and the source project hash. This exercises existing complete cached
artwork and audio, not fresh automatic production. The guard observed a maximum
sampled physical footprint of 1,825,361,100 bytes, below its 2 GiB diagnostic cap;
it reported no safety stop or remaining owned process. This result does not
identify or repair the cause of the earlier 19.8/30.1 GiB graphics observations.

The normal director dialog then accepted an independent audio-only project,
selected its three ordered recordings, transcribed them, planned two boards and
three visits, and requested one fresh illustrated board. It did not produce an
accepted video: an integrity-review failure was followed by an unnecessary model
review of the unchanged project, which subsequently timed out. Failed atomic
automatic production now records the original tool result and stops that turn.
Explicit follow-up remains available. Provider-review unavailability and a
completed negative integrity review have separate bounded, localized messages;
raw provider diagnostics are not copied into presentation state.

The manual region directions request editable foreground lettering, while timed
automatic teaching requires a physical object and its essential label to appear
as one complete unit. `ReferenceRegionPurpose.completeTeachingUnits` is selected
only by the director composition. The manual default directions, contour schema,
analysis deadline and unchanged returned region data remain shared and preserved.
The policy is not a geometric repair or a guarantee of model quality.

A real re-analysis of the same generated pixels, without new image generation or
hand-edited regions, proposed complete labelled folders and separate explanatory
objects. A subsequent independent visual review still rejected one source defect:
an arrow's white halo occludes the company folder's upper tab boundary. Do not
claim that proposal as a successful second fresh UI run, accepted pen animation,
or a restored hidden border. The source project remains unchanged. A replacement
image request needs the owner's additional image-budget authorization; full fresh
UI, intermediate native frames, audio/pen review, save/reopen, Undo/Redo, full suite
and Release qualification remain open.

### 2026-10-17 native diagnostic checkpoint

The original arrow-free PNG and recorded storyboard replay now pass complete-unit review and final actual 480px composition review. Native connectors reserve distinct stroke-spaced ports and survive deterministic save/reopen; the previously misleading shared junction is gone. Actual companion native text and ordered board visits are supplied to the composition reviewer. The native file proposal now distinguishes package identifiers from containing directories.

The recorded file-chrome synchronization failure is protected by `test/fixtures/scene_sync/group_phrase_conflict.json`: a later-linked tab underline preceded a filename linked to an earlier phrase within the same immutable group. The existing bounded phrase repair now receives that structural predecessor and retains source, layer order, explicit dependencies, speech and accepted emphasis. No scheduling deadline was weakened.

Diagnostic native output completed with three scenes, all 73.728 seconds of the three original recordings, save/reopen and one Undo/Redo. The bundled export produced H.264 1920x1080 at 30 fps, 2228 frames. Original audio byte/trim coverage is complete; nine acoustic alignment windows showed a maximum 24.3125 ms lag through AAC and strong correlation. This is acoustic evidence, not subjective listening approval. Actual decoded 1080p pen, code, returned board and terminal frames were inspected.

The diagnostic reused only the exact previously generated source PNG and storyboard: it is not a fresh ordinary generation success or a product resume feature. A separate fresh ordinary UI attempt is required, followed by current focused contracts, full sequential native-enabled suite, macOS Release and final strict/deep signing before acceptance/publication. At that checkpoint, no general product preparation resume was included; the later implementation and qualification below supersede that scope statement.


### Reviewed preparation and source6 continuation

The general product repository now stores a bounded, atomic preparation per
project, separate from documents and manual Studio drafts. Exact encoded-audio
identity/order/trims, transcript text, original source material, reference, model,
settings and current visual/unit policy determine reuse. Saved story, normalized
source and complete region/native-scene hashes are revalidated. Current pixel
integrity, connector composition/final actual-image review, speech timing and the
single document commit always run again. Owned pending writes cannot replace a
checkpoint after cancellation. Shared file/memory contracts and a connected
failure/new-session-resume test cover ownership, malformed/corrupt/oversized
inputs, stale changes and cache-hit pixel loss.

The source6 warm continuation reused the exact recorded native normalized region
inference PNG and accepted proposals. The raw generated PNG has a different
encoding and translucent-pixel normalization; comparing its SHA to the native
inference PNG was an error in the diagnostic replay helper, corrected without
changing source pixels or proposal coordinates. Model, reference and normalized
input hashes remain exact. Review now receives current expanded crop coordinates
and actual narration; incidental unnamed papers belong to their physical folder,
while separately named/explained files must remain complete. A real intentionally
cut pubspec file was rejected. Manual Studio region instructions are unchanged.

This continuation produced H.264 1920x1080/30fps with 2,227 frames and all 73.728
seconds of original recording bytes/trims in order. Actual decoded overview, pen,
code and returned-board frames were inspected. Nine acoustic windows showed
minimum correlation 0.99969 and maximum lag 10.3125ms; this is technical alignment
evidence, not subjective listening approval. The run completed in 399 seconds
including launch/build, peak summed owned RSS 2,123,840KiB, sampled physical
footprint below the 2GiB guard, no safety stop or orphan. These bounded observations
do not establish the cause or resolution of the historical large graphics
footprint.

A separate new normal UI session used the general product preparation with no
injected story/image/regions and new image RPC disabled. It reused both reviewed
boards, with zero generation, region or image-provider calls, ran current review
and timing, and exported another 1080p MP4. Moving an actual generated endpoint
through EditorCubit rerouted its connector; save/reopen and one local edit
Undo/Redo succeeded before restoring the production for export. The run completed
in 375.375 seconds including build/launch, peak summed owned RSS 1,856,672KiB,
with no safety stop or remaining owned processes. Original audio byte/trim
coverage and the nine-window 10.3125ms maximum acoustic lag were confirmed again.
Full sequential native-enabled tests, macOS Release and final strict/deep sealing
are still pending. The current
real sample is three complete Path recordings, not the full 13-minute user project.
Local validation/package only is authorized for this stage; no push/tag/publication.


The current focused gate exposed one pre-existing fixed-time assertion in the
rapid timing-edit test: it expected an asynchronously prepared preview after a
350ms sleep (220ms debounce plus artwork/plan work). The original isolated case
passed; the broader native-enabled run failed that readiness assertion. The test
now subscribes before the two edits and waits up to five seconds for actual
non-busy prepared state, then awaits its plan. Final pinned 1.4s, original project
identity and no additional speech analysis assertions remain. The complete
11-test controller file passes; no product synchronization behavior was changed.


The current seven focused contracts pass 415 tests (one opt-in performance
fixture is gated). Current native macOS background project import, director
creation/export and saved artwork revision gates each pass. The full sequential
native-enabled suite and local Release validation are running next; these
focused/native results alone do not close those gates.


The proven resume boundary is reviewed preparation, not arbitrary in-flight
production. ReferenceProduction completes the shared board generation/separation
work before the automatic owner reviews units/pixels and writes checkpoints;
its temporary draft repository is memory-only. A failure during generation or
separation, or before all required board production returns, may require that
preparation again. Neither the ordinary-resume sample nor repository tests prove
recovery at every production stage or successful new production from arbitrary
recordings. Some graphics use reported direct appearances when their available
spoken window cannot accommodate a safe full pen reveal; original audio is not
stretched or rewritten to disguise that limit.
