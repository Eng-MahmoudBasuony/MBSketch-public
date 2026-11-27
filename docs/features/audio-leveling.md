# Narration loudness leveling

The Scene menu and native project menu open **Unify narration loudness**. Select
individual narration clips or all narration across the saved project's scenes.
Choose a custom target (-30 to -10 LUFS, default -16) or an audible reference
within that range. Music, drawing audio, graphics, camera timing and scene holds
remain unchanged. This is local signal processing, with no AI or cloud service.

An isolated Cubit borrows the editor, waveform repository and loudness engine.
The engine owns cancellable FFmpeg jobs and temporary media. The dialog's audition
owns shared AudioPlayback/AudioTrimCubit resources, and disposes them at closure.
New input cancels prior work, invalidates its results and resets review. Stale
project drafts cannot commit. Prepare never mutates the project. The editor commits
all validated replacements once through existing document history; a no-op makes
no Undo entry. Unselected clips retain their original immutable objects.

## Review interface

The dialog presents three numbered steps: choose recordings, choose a listening
level, and listen/review. Recordings are grouped by scene; selection is tri-state
and partial selection is visible. Desktop widths show separate independently
scrollable recording and configuration panes; compact widths use one scroll flow.
The footer always explains the next required action, including empty selection,
invalid target, processing, conflicts and review before Apply. Only a reviewed,
verified draft enables Apply; changing scope or settings resets review. Processing
disables editable inputs and remains cancellable. Audition identifies whether the
listener is hearing the original or prepared recording. Technical preservation and
storage details are expandable. Colors come from the active theme and all interface
copy is localized for Arabic/RTL and English/LTR.

The small configuration subtree remains mounted and is reparented across layout
modes, retaining field buffers, validation and keyboard focus. A layout transition
keeps the active configuration field visible without taking focus from other
controls. Recording rows remain virtualized, with independently owned/disposed
scroll controllers. Regression coverage includes incomplete numeric text across
both width and height transitions in Arabic and English, followed by valid edits;
actual dialog routes cover Cancel, Apply, unchanged results and Undo/Redo.

## Processing and preservation

The bundled FFmpeg backend measures integrated loudness and true peak on the
retained trim, including existing clip gain, using `loudnorm`. Channel measurement
uses 48 kHz stereo consistently with prepared audition media. The default target
is an editable narration default, not a claim about every distribution platform.
A reference below -30, above -10, silent or unmeasurable is rejected explicitly.

A clip within 0.5 LU of target is retained byte-for-byte when its true peak is
already at or below -1 dBTP. Muted/silent/unmeasurable clips are never amplified.
Changed clips use measured two-pass loudness processing, oversampled limiting
with resampling headroom and at most three measured correction attempts. Prepared
output aims within 0.2 LU; final acceptance is within 0.5 LU with true peak <= -1.
A remaining mismatch is reported and cannot be applied. Limiting changes peaks;
this does not remove noise or repair already distorted source recordings.

Normalized PCM occupies exactly the original full source clock: the retained trim
is processed, prefix/suffix preserve prior effective gain, and each segment's
length is pinned before concatenation. Placements, trims, IDs, names, source
length and drawing flags are preserved. Manual clip volume remains untouched for
no-op clips; processed gain is baked and their fader becomes 1.0.

Prepared lossless stereo 16-bit WAV is stored as ordinary `AudioClip.data`; preview,
waveforms, shared audio timeline and export consume that same payload. A single
optional `beforeLeveling` clip stores the pre-processing bytes, gain and trim in
the project, without nested backups. Subsequent leveling keeps the first source.
Legacy projects without this field retain their existing behavior. Trim and volume
editors preserve the backup, while replacing the recording starts a new source.
Native staging uses WAV for prepared clips despite their preserved display names;
web playback uses the WAV MIME type. No source file on disk is overwritten.
A single export audio lane uses `anull` rather than a redundant one-input `amix`: a
real AAC export regression reproduces FFmpeg 8 truncation with that redundant
mixer. Multi-lane normalization and sequential narration grouping are preserved.

Measurements are cached in a 32-entry LRU keyed by payload, trim, gain, decoded
source duration and processing policy. Preparation reuses same-target results,
including when selection changes. Reusable prepared results and selected prepared
media are bounded to 512 MiB; any clip requiring >128 MiB PCM is rejected. PCM,
encoding and measurement are never repeated on a playback frame.
The shared native waveform decoder streams and reduces PCM on a worker. Waveform
large-recording cache keys are content digests; oversized native recordings can occupy the bounded cache
alone without retaining encoded source keys. Small recordings retain immediate
content-cache delivery up to 2 MiB. A local cold String-key microbenchmark
measured 2.68–3.08 ms at this upper bound (not a frame benchmark); larger
recordings use worker digests. Web retains its existing cache policy because web
compute is not a worker. Existing byte/count eviction and
small-detail/high-frequency peak behavior remain covered. FFmpeg performs
DSP outside the UI thread; hashing and base64 conversion use workers.

## Limits and evidence

The backend is enabled on native FFmpeg-supported platforms; macOS is the verified
platform for this implementation. Web can play saved WAV results but cannot run
leveling. Per-clip target readings describe prepared stereo narration, rather
than the entire exported master: music, fades, mono downmix and mixing can affect
final mixed loudness/peak. Source noise and differences in microphone timbre remain.
A lossless copy plus the preserved original increases saved project size and
native playback/cache memory. Bounded measurements are not proof of unlimited
session performance or absence of every possible leak.

Focused regression tests cover selection, reference exclusion, unchanged clips,
silence, repeated processing, backup roundtrip, partial scope, stale/cancelled jobs,
manual timing, no-op history, one Undo/Redo and Arabic/English layouts. Native tests
measure actual quiet/loud/spiky signals, cache invalidation and exported AAC. A
fixture-gated Hosted test prepares real approved narration and preserves an
independent `.mbsketch` copy. Local evidence is under `artifacts/audio-leveling/`;
no installer, tag, push or release is published by this feature task.

Filter contracts: [FFmpeg loudnorm and alimiter documentation](https://ffmpeg.org/ffmpeg-filters.html).
