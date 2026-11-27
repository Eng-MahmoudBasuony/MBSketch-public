# Saved multi-scene reference regression

These are the two original approved transparent boards and automatic element
proposals from EP01_01_Scene 4 reported on 2026-09-30. Script text, audio, user
preferences and unrelated projects are excluded. The first board reproduces
partial letters baked into the frame, clipped folder borders, and contained
lettering punched out of coloured surfaces. The second protects a whole window,
crossing dependency arrows, captions and disconnected details.

`reference_sequence_test.dart` checks local preparation, preserved originals and
identities, repeat preparation, and the enclosing frame's foreground leakage.
With NATIVE_EXPORT_TEST=true it also traces real SVGs and samples each element's
quarter, intermediate and completed reveal through cached preview and export,
checks that later elements cannot erase existing ink, and compares hand frames.
Set REFERENCE_SEQUENCE_EVIDENCE=1 to write review PNGs under artifacts.

Synthetic boundary/ownership/repair cases in reference_crop_bounds_test.dart
protect manual masks, disconnected glyph components, frame integrity and
idempotent repair geometry. Existing reference fidelity/motion/compositing and
cutout suites remain required. Reconstructed hidden background is a local colour
estimate: the approved board and final child texture stay available; this is
not a claim of semantic segmentation for arbitrary artwork.
