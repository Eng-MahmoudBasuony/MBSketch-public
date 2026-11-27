# Reference containment regression

`frame-after-folder.json.gz` contains two original approved SVG elements and their embedded source pixels from the reported Package scene, with the folder drawn before its containing frame. Artwork, positions and per-element timing are preserved; other scenes and unrelated project data are omitted.

The frame intentionally contains opaque white underpainting. At completion, ordinary layer-order compositing covers the previously drawn blue folder. The regression checks intermediate and settled frames, retained white fill, active hand, cached preview/export parity, immutable saved data and conservative containment fallbacks. It must not be fixed by removing white artwork or changing drawing times.
