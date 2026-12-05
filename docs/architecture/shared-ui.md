# Shared UI components

Canonical reusable UI lives in `lib/features/design_system/presentation`. These
are custom Widgets composed over native Flutter Widgets, with explicit APIs for
the controls already used by the application. They do not own document history,
validation rules, translation catalogs, network requests or workflow state.

| Location | Responsibility |
| --- | --- |
| `typography/app_text.dart` | Already-resolved strings, inherited text or title/body/label/caption TextTheme roles, rich text |
| `typography/app_selectable_text.dart` | Native selectable text and caller-owned focus |
| `buttons/app_button.dart` | Primary/secondary/text/elevated/tonal Material buttons, icon variants, optional externally controlled loading |
| `buttons/app_icon_button.dart` | Standard/outlined/filled/tonal icon actions, native tooltips and selected/disabled semantics |
| `fields/app_text_field.dart` | Native text/form fields; callers retain controller/focus ownership |
| `fields/numeric_field.dart` | Existing stable numeric editing buffer and validation policy |
| `dialogs/app_dialog.dart` | Native alert/surface/fullscreen dialog presentation; caller owns route completion |
| `images/app_image.dart` | Explicit raster and SVG source adapters; native cache/decoding and caller error/loading UI |
| `feedback/app_progress_indicator.dart` | Native circular/linear operation progress |
| `layout/`, `panels/`, `settings/` | Existing bounded workspaces, responsive/split policies and settings composition |

```dart
AppText.title(context.l10n.projectSettings)
AppText.body(project.title)
AppButton.primary(
  onPressed: canSave ? save : null,
  loading: saving,
  child: AppText(context.l10n.save),
)
AppTextField(controller: controller, focusNode: focusNode)
AppImage.asset(BrandAssets.wordmark, excludeFromSemantics: true)
```

Translations remain in ARB/gen_l10n. The text component never translates strings.
Existing dynamic application/status messages may use the established
`context.localizeMessage` boundary; new static UI uses typed `context.l10n` values.
No compatibility alias remains for the old localized text Widget.

The default AppText inherits the surrounding DefaultTextStyle, preserving button
labels and other context styles. Named roles opt into the existing TextTheme;
no fixed color, font or text-scale override is introduced. Local exceptional
styles can be supplied explicitly. Native button styles (`FilledButton.styleFrom`
etc.) remain supported; the shared Widget owns construction and common behavior.

AppButton loading is opt-in. It disables both activation callbacks, retains the
label's geometry and accessible name and shows decorative progress. The caller
still prevents duplicate workflow work and publishes loading/errors. Do not add
a second state manager inside the component.

AppTextField never disposes borrowed controllers or FocusNodes. Its outer key
identifies the custom Widget; form clients needing native FormFieldState can use
`formFieldKey`. Tests inspecting a native control under a keyed wrapper should
find that descendant, retaining the original behavior assertions.

AppImage has explicit `.asset`, `.network`, `.memory`, native `.file`, `.svgAsset`,
`.svgNetwork`, `.svgMemory`, `.svgString` and borrowed `.raw` constructors. It does
not guess format from an extension or introduce another cache. Native file
providers are conditionally imported; browser-picked files use bytes. Raster and
SVG fit/filter defaults remain native, errors reach caller-provided handlers and
original assets stay unchanged. Document artwork still uses the existing shared
preview/export renderer rather than these UI adapters.

Screen-private composition stays in each feature. Reuse existing SettingsDialog,
SettingsWorkspace, menu and split controls rather than wrapping every layout
primitive. Constraints, wrapping and scrolling remain with those components and
the screen. Supported text scaling, short/narrow viewports, keyboard insets,
RTL shell and intentional LTR document/time coordinates remain testable contracts.

`tool/localization/check_localization.py` checks typed static wording and rejects
construction of covered native primitives outside their canonical adapters in
feature presentation. Native APIs remain available to the adapter implementation,
platform/document renderers and tests. The guard is not a performance guarantee;
behavior, pixels, lifecycle and actual platform compilation are checked separately.
