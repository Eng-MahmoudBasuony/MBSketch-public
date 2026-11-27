# Downloadable drawing fonts

Open Add/Edit Text → Font family → Download Arabic fonts. The initial curated catalog contains Tajawal, Amiri and Almarai in Regular/Bold. These faces contain Arabic and Latin glyphs; an installed device face lacking Arabic cannot be fixed by downloading that same face again.

Downloads use pinned Google Fonts repository URLs and SHA-256 verification, a 30-second timeout and an 8 MiB response bound. OFL notices are bundled in assets/fonts. No API key or operating-system font installation is required. http provides the same client interface for web/native; crypto verifies the known font bytes.

FontDownloadCubit holds immutable progress/error/downloaded state. Native downloads persist under the app support directory's downloaded-fonts folder; web caches the small curated faces in app preferences. Cancelled dialogs do not apply a font; an already-running download can finish caching. Failed downloads leave current artwork unchanged and can be retried.

Selecting a downloaded face uses the existing base64 fontData path, embedding the actual bytes in the saved project. The project therefore retains its face even without the local cache. Rendering remains on the existing preview/canvas/export path. Existing web complex-script shaping limitations still apply; download availability does not add a web shaping backend.

Validation covers hash rejection/retry, offline reuse, fontData serialization, and catalog integrity. Six downloaded faces were rendered with mixed Arabic/English text without missing-character warnings. Existing user project fonts and text remain unchanged until the user selects another face and applies the edit.

Native macOS Release smoke check: downloaded Tajawal Regular through the font picker in an isolated app, selected it automatically, and visually confirmed connected «بسم الله» in the live preview without missing-glyph warnings.
