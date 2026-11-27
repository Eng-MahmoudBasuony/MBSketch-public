# Interface languages

Use the globe button in the top bar to select **العربية** or **English**. English remains the initial default. Selection is saved independently of project documents under `mbsketch.language` and restored on startup.

The interface uses bundled Inter 4.1 (https://github.com/rsms/inter/releases/tag/v4.1) in Regular, Medium, SemiBold and Bold weights; its OFL license is in `assets/fonts/Inter-LICENSE.txt`. Arabic interface glyphs use bundled Tajawal Regular/Medium/Bold in either interface language, with Noto Sans Arabic as a secondary fallback. The MBSketch wordmark uses bundled Outfit with medium-weight blue MB and regular-weight Sketch. Project artwork fonts are independent of the interface font.

Arabic mirrors menus, panels and dialogs and uses the bundled Tajawal font (license in `assets/fonts/Tajawal-OFL.txt`). The canvas, timeline and numeric inputs keep physical left-to-right coordinates. Switching language keeps the existing editor instance, project content, undo history and renderer.

`LanguageCubit` owns immutable language state and serializes persistence; failed saves retain the previous language. `lib/l10n/app_strings.dart` centralizes interface translations and named placeholders. User project names, imported filenames, artwork text and font names are never translated. Underlying enum values, document fields and file extensions do not depend on the interface locale. Native operating-system file panels and menus follow the operating system language; low-level diagnostic messages can retain their original wording.

## Validation

- Tests cover save/reload, overlapping writes, failed persistence, stale loading, Arabic launch at 390 px, Arabic/English switching, RTL interface with LTR timeline, translated project settings, and unchanged serialized project content.
- Startup and editor widget scenarios run in separate test isolates because they load native decoded artwork assets.
- UI Arabic rendering is separate from artwork text outline shaping. Native Arabic artwork now uses HarfBuzz (see ARABIC_SHAPING.md); changing interface language does not alter artwork geometry.

Validated on 2026-09-10: 99 tests passed, analyzer clean, macOS Release / Web Release / Android Debug / unsigned iOS Release builds succeeded. Native macOS review covered the Arabic launch page, language popup, new-project dialog, mirrored editor and scrollable project settings in an isolated review bundle. Native OS dialogs remain system-localized; physical Android/iOS/Windows/Linux UI review was not performed.

Brand typography sources: https://github.com/googlefonts/tajawal and https://github.com/Outfitio/Outfit-Fonts. Bundled Outfit license: `assets/fonts/Outfit-OFL.txt`. Wordmark text stays LTR in both locales and adapts its contrast to light/dark themes.
