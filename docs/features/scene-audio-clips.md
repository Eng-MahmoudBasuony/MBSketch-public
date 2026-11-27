# Multiple scene narration recordings

The scene owns one immutable list of source placements. A placement has an ID,
source audio/trim/gain, source duration and scene-local start. Legacy single
voiceover JSON remains readable and retains its established transition behavior.
Modern placements serialize once; the old single-source field is not a second
persisted copy of the same encoded recording.

## Editing

Use Scene Settings > Manage scene audio clips, or Manage scene audio clips in
existing narration settings. Import one or several files, review their displayed
order, drag to reorder, and select a recording to reuse the trim/gain controls.
Consecutive mode recomputes starts after reorder/trim. Turn it off to edit starts
and gaps explicitly. Narration overlap is rejected in this initial version.

Apply validates the captured scene, document epoch and revision. It commits once
through EditorCubit history. Cancel does not mutate the document. If audio exceeds
the scene, explicitly choose Extend the scene hold to fit audio; drawings/camera
motion remain unchanged. Existing holds are not automatically shortened on removal.
The scene-settings parent preserves hold changes made by nested audio editing.

Imports run sequentially, report failed filenames and retain successful imports
in the draft. Limits are 32 recordings and 64 MiB encoded-source input bytes per
scene draft. A known oversized selected file is rejected before reading its bytes.
Waveform peak decoding streams PCM and the shared repository bounds retained
encoded keys to 32 MiB as well as 12 entries. On native platforms, large audio encoding/decoding and source hashing run off
the UI isolate. Applying drafts compares scalar values and shared payload
references without serializing large source audio or unrelated artwork. Playback
retains at most three prepared source futures and stages the following recording
ahead of its boundary. Closing a draft invalidates late
results; it does not claim to terminate a decoder already running.

## Playback and export

Both timeline layouts display scene-local recording regions using the existing
band/waveform widgets. Clicking a band opens that recording in the draft, while
the legacy single-recording editor remains supported. The shared audio region resolver feeds playback seeking
and native/web export filters. Playback retains one narration player and one
background player. Boundary changes use the existing serialized/coalesced media
request queue without restarting background music. Regions are cached per plan,
not rebuilt on each clock tick.

Export combines non-overlapping recordings of a scene into one narration lane
before existing final mix normalization, preventing extra delayed silent clips
from reducing gain. Legacy single-recording transition/hold behavior remains
covered by the original tests. Native playback source switches remain subject to
platform decoder latency; sample-exact gapless playback is not claimed from unit
tests. The export audio sample test verifies constant gain and explicit silence.

## Validation

Focused coverage includes old JSON/source metadata, multiple-placement round-trip,
trim/ordering/manual gaps, overlap/identity rejection, draft cancellation and
partial imports, explicit hold extension, stale sessions and Undo/Redo, bounded
waveform retention, real FFmpeg gain/gap output, player reuse/background continuity,
and English/Arabic dialog cancellation at narrow/wide widths.

Full sequential native-export tests, analyzer and macOS Release packaging remain
required before publishing this feature.

## Recording interaction regressions

Keep overflow validation and explicit hold extension visible in the dialog footer,
independently of the content scroll position. Audio settings borrow the parent
scroll area and use recording identity to isolate focused numeric buffers.
Removing a selected recording selects the nearest remaining recording; no audio
is removed from the document until Apply.

Timeline recording selection now carries its editor-only recording ID. The
preview range uses the shared audio region resolver; trimming and reordering
reconcile that range, and removal disables a stale selection rather than playing
another recording. Legacy single-recording selection retains its scene-wide
interval. Full-scene playback remains available.

Regression checks cover three actual AAC/M4A files with different sample rates
and channel counts through import, Apply, save/reopen and native mixing, as well
as visible footer controls at 1360x850 and 520x600 in English and Arabic.

The upstream Darwin 6.5.0 getDuration branch responded with the duration then
fell through to the default result(1). The local MIT-licensed patch adds its
missing return only. `python3 tool/verify_native_audio.py` runs actual macOS
players through three sources and continuous background playback, and rejects
the duplicate-channel diagnostic. It is a permanent prepare_release gate.
The same smoke test is verified to fail against the unpatched native branch.
