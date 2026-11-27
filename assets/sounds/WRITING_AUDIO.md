# Writing presets

Derived from the user-supplied `writing_paper_pencil.wav` and
`writing_paper_soft.wav`. Original source files remain unchanged.

Processing: FFmpeg `highpass=f=70,afade=t=in:d=0.03,areverse,afade=t=in:d=0.03,areverse`.
Output: mono, 48 kHz, signed 16-bit PCM. No duration change or normalization.
Both boundary samples are zero. Default playback volume: 0.35, adjustable.

These are alternatives in the existing background-music slot. Drawing-only
mode gates that slot over visible vector graphic intervals and excludes delays,
transitions and terminal hold. Its 15 ms envelope is evaluated by the native
player during preview and by FFmpeg at audio-frame granularity during export;
device scheduling does not guarantee sample-identical preview output.

Validation: decoded-sample FFmpeg test verifies silence outside the drawing
interval and nonzero audio inside it. Subjective listening review is still needed.
