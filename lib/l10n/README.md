Localization source and generation

`arb/app_en.arb` and `arb/app_ar.arb` are the wording source. Keep semantic IDs
stable when editing translations. `l10n.yaml` generates typed AppLocalizations
under `generated/`; never edit generated Dart by hand.

After changing ARB resources, run:

    flutter gen-l10n
    python3 tool/localization/generate_message_adapter.py
    python3 tool/localization/generate_message_adapter.py --check

Resolve ordinary UI strings with `context.l10n.save` or generated parameterized
methods, then display them with `AppText(context.l10n.save)`. Use the title/body/
label/caption constructors for existing TextTheme roles. AppText has no translation
lookup; user content remains `AppText(project.title)`. See
[shared UI components](../../docs/architecture/shared-ui.md). sceneCount is an
intentional ICU plural with a numeric count; its English/Arabic singular, dual
and plural wording differs from the old blanket template. Reasoning effort
properties preserve the existing English fallback values (none/minimal/low/
medium/high/xhigh/max/ultra), while their legacy model identifiers and Arabic
wording remain unchanged.

AppString.resolve supports the existing Object argument map at editor/helper
boundaries. Ordinary placeholders retain their original toString behavior and
missing-argument placeholder text. Only numeric ICU arguments are explicitly
coerced at that compatibility boundary; invalid/nonfinite values are rejected.

The generated legacy adapter is deliberately retained for existing application
errors, stages, asset names and presentation label wrappers. Those existing
messages are marked `x-legacyBridge: true`; it maps exact source wording to a
typed key, never to a handwritten Arabic dictionary. This preserves existing
Arabic behavior while static callsites move to typed APIs. New static UI uses
typed keys and must not use localizeMessage as an escape hatch.
User-authored names/content go directly to AppText. Unknown boundary content passes
through exactly, including literal braces, without translation/interpolation.

`x-legacyKey` records exact original English identity. `x-legacyDictionary`
distinguishes the original1513-message catalog from newly approved static text.
Inline wording that intentionally differs in Arabic has a separate semantic ID
and `x-inlineTokens`, so it cannot override the original boundary translation.
The optional generator --index output is an ignored migration aid, not another
translation source. Runtime adapter and enum are generated only from ARB metadata.

ARB values use ICU apostrophe escaping; literal braces are quoted while actual
placeholders remain declared in metadata. Intentional Arabic bidi isolation
controls are preserved. The generation header suppresses only the corresponding
text_direction_code_point_in_literal lint in generated files, without changing
wording, Unicode controls or analyzer coverage elsewhere.
