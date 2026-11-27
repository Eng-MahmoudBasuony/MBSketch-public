# Pencil recording

`writing_pencil.wav` is the owner-approved second cleaned revision (2026-09-28).
It retains mono PCM16, 48 kHz, 575490 samples and 11.989375 seconds.

Approved SHA-256: `100019debce6c273624cc9b72ceea0d5f78ed1942375b19036e380ccd4561fa2`.
Original SHA-256: `339a63a63c6b02a4e12b7548539564dc8f0ef8927624fc5ac96e4389c59d5a2a`;
the original remains in source history through v0.8.88.

Processing used offline SciPy DSP: zero-phase narrow 12 kHz notch (Q 240),
followed by a wider notch at the same frequency (Q 80) and smooth adaptive
spectral resonance attenuation above 2.5 kHz. No resampling, time stretching,
noise gate or normalization was used. The second pass changed energy below
2 kHz by less than 0.001 dB; peak level is approximately -8.18 dBFS.

Only the bundled recording changed. Existing project-embedded audio, volume,
trim, drawing-only settings and preview/export mixing are not migrated or
modified. New selections of the Pencil preset and template suggestions embed
the approved recording.
