# Wheat skin ink pen

Asset: `assets/hands/ink-pen-wheat-right-v1.png` (RGBA, 1536×1024).
App ID: 12, appended after all existing hands. Nib anchor: (276, 636) source
pixels. Uses the existing 0.3 hand scale and shared preview/export placement.
Arabic label: يد قمحية · قلم حبر.

Created with the built-in image-generation tool, then cleaned locally with
explicit user authorization. The generated background contained a checkerboard;
edge-connected neutral background was removed, detached residue discarded,
and the narrow antialias boundary decontaminated with interior colors.
Existing hands are unchanged. White/navy/green composite previews and the local
processing script are retained in `artifacts/hand-designs/`.

Design prompt: A photorealistic adult right hand with warm wheat/tan olive skin,
short clean nails, holding a matte black fine-tip ink marker in a natural
tripod grip. Above/oblique view, nib pointing lower-left, forearm extending
lower-right. No pencil, logos, extra fingers, paper, glow, or shadows outside
the subject. Landscape 1536×1024 transparent sprite for a whiteboard editor.

Final generation edit prompt: "Edit this exact hand image into a CLEAN
TRANSPARENT CUTOUT for software overlay. Keep the hand, warm wheat skin, black
ink marker, pose, size and positions identical. Remove ALL surrounding soft
halo, brown glow, gray fog and shadows OUTSIDE the silhouette of the hand and
pen. Those pixels must be fully transparent alpha 0. Hand and pen interiors
must be fully opaque alpha 255, not semitransparent. Only a narrow 1-2 pixel
antialias fringe at the silhouette edges. Do not add or paint a background.
Preserve original 1536x1024 canvas and nib location. The only objects with
nonzero alpha are the physical hand, forearm and marker. No floating detached
shadows or glow."

The tool did not deliver correct alpha for this edit; the authorized local
cleanup produced the final asset. Regression checks cover old/new ID roundtrip,
transparent exterior samples, opaque skin/nib, and placement at the draw point.
