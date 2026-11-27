# Unified approved identity

The opening wordmark uses the approved rounded MB silhouette with the previous cream material. The 736 × 240 canvas, every Sketch pixel and all pixels outside the MB edit mask remain unchanged. The old wordmark is retained only as a regression fixture; the runtime bundle uses `logo-rounded.png`. Pencil, stroke, paper, sound and opening clock are unchanged.

`BrandAssets` names the shared runtime identity. UI wordmarks use its artwork rather than a font approximation. Light surfaces use an existing inverse-surface token for legibility. The compact symbol combines the same MB and approved pencil; `tool/generate_brand_assets.py` derives all macOS/iOS/Android/web/Windows launcher sizes and existing SVG renderer adapters from these approved assets. Raster images are embedded in SVG adapters, not automatically traced into vector paths.

Existing optional video branding keeps its footprint, opacity, corner and layering behind artwork. Screenshot branding retains the owner labels and footprint. The built-in parchment brand changes only inside its existing mark region; its actual canvas paper crop remains pixel-identical. User-imported artwork/logos, project settings, IDs, timing and manual overrides are preserved.

The original reference contains extraction speckles. Two generative attempts reproduced them and were rejected; the accepted local MB patch uses the supplied MB silhouette with median cleanup and intact-source color samples. This is a cleaned reference-based silhouette, not a claim of exact recovery of an original vector/font file.

Focused tests verify protected RGBA pixels, paper preservation, shared wordmark use in both brightness modes, launcher image contracts and existing brand toggle/corner, compositing, preview/export and snapshot contracts. Platform asset generation is verified for all shipped icon targets; native launch validation is performed on macOS only.

Compact wordmarks retain their prior nominal cap size through a named optical scale. PWA maskable variants keep all foreground inside the standard 80% safe circle. Editor text/SVG golden comparisons changed only inside the existing 48-pixel header; editor content below it remains identical.
