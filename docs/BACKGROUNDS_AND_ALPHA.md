# Backgrounds and transparent export — MBSketch 0.2.0

1. Open **Project Settings → Canvas background**.
2. Select **Transparent**, then **Apply**.
3. In **Export**, choose **MOV · ProRes 4444 · Alpha · 30 fps**.
4. Import the MOV into Final Cut and place it above another video or background.

**Default board** preserves the existing whiteboard, blackboard, or greenboard setting, including in older projects. The project stores the background setting and the editor, preview, and export use the same renderer.

The checkerboard appears only in the editor interface. Transparency applies to the canvas background and preserves white areas within SVG artwork and images. Transitions on transparent canvases fade the content without adding a white rectangle. Default board transitions retain their existing behavior.

**PNG frame sequence** also preserves alpha. H.264 MP4 is unavailable for transparent exports. Use the macOS or another supported native build for MOV export. On the web, export PNG frames or open the project on macOS. ProRes files are generally larger than MP4 files.

Background options include Solid color, Notebook, Graph paper, Cream, Chalkboard, Soft gradient, Warm white, Blueprint, Kraft, Dark, and Linen. The vector patterns use a design height of 720 units to preserve their proportions across preview and export. Grid cells stay square in portrait and square layouts.

## Verification

- ProjectSettings migration/defaults, copyWith and serialization tested for every background.
- Transparent preview/export transitions and semi-transparent pixels tested.
- PNG ZIP decoded and checked for alpha without checkerboard contamination.
- Real FFmpeg MOV encoded at 1920×1080/30 fps, ProRes 4444, and decoded to inspect alpha and RGB.
- The bundled macOS FFmpegKit library was also invoked directly using the raw RGBA input and ProRes options; decoded background alpha=0 and half-opacity red alpha=129/255, RGB=255/0/0.
- Native settings UI inspected; the dialog was cancelled, preserving the user's current project settings. Recovery backup: artifacts/before-background-review-recovery.mbsketch.
- Final Cut import/compositing itself has not been exercised. Codec suitability follows Apple's documentation; no pixel-identical comparison with Inkplainer's browser renderer is claimed.

Sources: [Inkplainer background presets](https://github.com/NadirWeb-App/Inkplainer-OS), [Apple ProRes alpha support](https://support.apple.com/en-us/101763), [FFmpeg ProRes encoder](https://ffmpeg.org/ffmpeg-codecs.html#ProRes).
