import json
from pathlib import Path
import tempfile
import unittest

from check_localization import catalog_errors, check, load_catalog, load_exceptions, placeholders, source_errors


class LocalizationGateTest(unittest.TestCase):
    def catalogs(self):
        return (
            {"greeting": "Hello {name}", "@greeting": {"placeholders": {"name": {"type": "Object"}}}},
            {"greeting": "أهلًا {name}"},
        )

    def test_matching_catalog_and_placeholder_contract_passes(self):
        self.assertEqual(catalog_errors(*self.catalogs()), [])

    def test_missing_extra_blank_or_duplicate_json_entries_reject(self):
        english, arabic = self.catalogs()
        self.assertTrue(catalog_errors(english, {}))
        self.assertTrue(catalog_errors(english, {**arabic, "extra": "إضافي"}))
        self.assertTrue(catalog_errors(english, {"greeting": " "}))
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "app.arb"
            path.write_text('{"greeting":"First","greeting":"Second"}')
            with self.assertRaisesRegex(ValueError, "Duplicate JSON key"):
                load_catalog(path)

    def test_missing_or_renamed_placeholder_and_orphan_metadata_reject(self):
        english, arabic = self.catalogs()
        self.assertTrue(catalog_errors(english, {"greeting": "أهلًا"}))
        self.assertTrue(catalog_errors(english, {"greeting": "أهلًا {other}"}))
        self.assertTrue(catalog_errors({"greeting": "Hello {name}"}, arabic))
        self.assertTrue(catalog_errors({**english, "@absent": {}}, arabic))

    def test_icu_literals_do_not_become_placeholder_declarations(self):
        self.assertEqual(placeholders("Can''t parse '{'json'}': {error}"), {"error"})
        self.assertEqual(placeholders("{count, plural, one{One} other{{count} items}}"), {"count"})
        with self.assertRaisesRegex(ValueError, "Unclosed ICU"):
            placeholders("Unclosed '{quote")

    def test_duplicate_original_legacy_keys_are_not_silently_overwritten(self):
        metadata = {"x-legacyDictionary": True, "x-legacyKey": "Unavailable"}
        english = {"one": "Unavailable", "two": "Unavailable", "@one": metadata, "@two": metadata}
        self.assertTrue(catalog_errors(english, {"one": "غير متاح", "two": "غير متوفر"}))
        english["@two"] = {**metadata, "x-legacyDictionary": False}
        self.assertEqual(catalog_errors(english, {"one": "غير متاح", "two": "غير متوفر"}), [])

    def test_typed_ui_dynamic_messages_and_user_values_pass(self):
        source = """
          AppText.title(context.l10n.projectSettings);
          AppText(context.l10n.cancel);
            AppText(context.localizeMessage(category.label));
            AppText(switch (value) {'ar' => context.l10n.arabic, 'en' => context.l10n.english, _ => context.l10n.auto});
          AppText(context.localizeMessage(state.message));
          AppText('$index'); AppText('${project.title}'); AppText('• ${project.title}');
          // Text('A comment is not UI'); context.tr('Example');
          /* nested /* Text('Also a comment'); */ LText('Example'); */
          final prose = "Text('Not executable UI')";
        """
        self.assertEqual(source_errors(source, "lib/features/example/presentation/view.dart"), [])

    def test_literal_ui_and_compatibility_bypasses_reject(self):
        for source in (
            "const Text('Forgotten label')", 'Text(r"Raw label")',
            "Text('''Multiline\nlabel''')", "SelectableText('Raw')",
            "LText('Cancel')", "LText.message('Cancel')", "context.localizeMessage('Cancel')",
            "LText(enabled ? 'Cancel' : 'Done')",
            "LText.message(switch (value) {'ar' => 'A static UI label', _ => label})",
            "context.localizeMessage(enabled ? 'Cancel' : 'Done', {'n': 3})",
            "context.tr('Cancel')", "arabicStrings[value]",
            "Tooltip(tooltip: 'Raw tooltip')", "InputDecoration(labelText: 'HEX')",
            "Tooltip(message: 'Raw tooltip')", "TextSpan(text: 'Raw span')",
            "Semantics(label: 'Raw accessible label')",
            "InputDecoration(suffixText: 'seconds')",
            "Text('Tracking target ${index + 1}')",
            "Text('123' 'Forgotten second segment')",
            "Text('${index}' 'Forgotten second segment')",
            "AppText('Forgotten label')", "AppText.title('Forgotten title')",
            "AppText.body(r'Raw label')", "AppSelectableText('Forgotten content')",
        ):
            with self.subTest(source=source):
                self.assertTrue(source_errors(source, "example.dart"))

    def test_feature_ui_uses_shared_components_and_native_adapters_remain_valid(self):
        for source in (
            'Text(context.l10n.save)', 'FilledButton(onPressed: save, child: child)',
            'OutlinedButton.icon(onPressed: save, icon: icon, label: label)',
            'TextField(controller: input)', 'TextFormField(validator: validate)',
            'AlertDialog(content: content)', 'Image.asset(path)',
            'SvgPicture.string(source)', 'RawImage(image: image)',
            'CircularProgressIndicator()', 'LinearProgressIndicator(value: progress)',
        ):
            with self.subTest(source=source):
                self.assertTrue(source_errors(source, 'lib/features/example/presentation/view.dart'))
        source = '''
          AppText(context.l10n.save);
          AppText.body(project.title);
          AppButton.primary(onPressed: save, child: label);
          AppImage.svgString(source);
          final style = FilledButton.styleFrom(padding: padding);
          final example = "Text(context.l10n.save)";
          // Text(context.l10n.save)
        '''
        self.assertEqual(source_errors(source, 'lib/features/example/presentation/view.dart'), [])
        self.assertEqual(source_errors('Text(data)', 'lib/features/design_system/presentation/typography/app_text.dart'), [])
        self.assertEqual(source_errors('Text(data)', 'lib/core/platform/native_adapter.dart'), [])

    def test_retired_localization_widget_cannot_reappear(self):
        self.assertTrue(source_errors('LText(AppString.save)', 'lib/view.dart'))

    def test_nested_interpolation_map_access_and_bidi_escapes_are_not_static_ui(self):
        for source in (
            "Text('${context.l10n.batchEdit}${selected ? ' (${items.length})' : ''}')",
            "Text('${issue.flag ? '⚠' : '•'} ${context.localizeMessage(issue.message)}')",
            "Text('${AppString.seconds.resolve(context.l10n).replaceAll('{time}', '${start}–$end')}')",
            "Text('${context.l10n.period}: \\u2066${state.span}\\u2069 ${context.l10n.secondsUnit}')",
            "context.localizeMessage(item['name'])",
            "context.localizeMessage(values[0]['name'].toString())",
            "Tooltip(tooltip: '#${color.toRadixString(16).padLeft(6, '0')}')",
        ):
            with self.subTest(source=source):
                self.assertEqual(source_errors(source, "example.dart"), [])

    def test_real_fallbacks_and_bypasses_inside_interpolation_still_reject(self):
        for source in (
            "context.localizeMessage(error ?? 'A real fallback message')",
            "context.localizeMessage(['Linear', 'Smooth'][index])",
            "Text('${context.localizeMessage('A real static label')}')",
            r"Text('\u0043ancel')",
            'Text(r"$literalWord")',
        ):
            with self.subTest(source=source):
                self.assertTrue(source_errors(source, "example.dart"))

    def test_reviewed_technical_exception_is_exact_in_sink_value_and_path(self):
        exception = {"sink": "labelText", "value": "HEX", "reason": "Standard hexadecimal notation", "path": "lib/color.dart"}
        used = set()
        self.assertEqual(source_errors("InputDecoration(labelText: 'HEX')", "lib/color.dart", [exception], used), [])
        self.assertEqual(used, {0})
        for source, path in (
            ("InputDecoration(labelText: 'Hexadecimal color')", "lib/color.dart"),
            ("Text('HEX')", "lib/color.dart"),
            ("InputDecoration(labelText: 'HEX')", "lib/another.dart"),
        ):
            self.assertTrue(source_errors(source, path, [exception]))

    def test_exception_file_rejects_missing_reason_wildcards_and_api_bypasses(self):
        base = {"sink": "labelText", "value": "HEX", "reason": "Technical notation"}
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "exceptions.json"
            for entry in (
                {**base, "reason": ""},
                {**base, "path": "lib/**"},
                {**base, "path": "lib/../test.dart"},
                {**base, "sink": "localizeMessage"},
                {**base, "sink": "LText.message"},
            ):
                path.write_text(json.dumps([entry]))
                with self.assertRaises(ValueError):
                    load_exceptions(path)
            path.write_text(json.dumps([base, base]))
            with self.assertRaisesRegex(ValueError, "Duplicate UI literal"):
                load_exceptions(path)

    def test_end_to_end_missing_file_and_source_line_are_reported(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "lib/l10n/arb").mkdir(parents=True)
            english, arabic = self.catalogs()
            for locale, catalog in (("en", english), ("ar", arabic)):
                (root / f"lib/l10n/arb/app_{locale}.arb").write_text(json.dumps(catalog))
            (root / "lib/widget.dart").write_text("// heading\nText('Untranslated');")
            report = check(root)
            self.assertEqual(report["messages"], 1)
            self.assertEqual(report["sourceFiles"], 1)
            self.assertIn("lib/widget.dart:2", report["errors"][0])
            (root / "lib/l10n/arb/app_ar.arb").unlink()
            self.assertTrue(any("app_ar.arb" in error for error in check(root)["errors"]))
            (root / "lib/widget.dart").unlink()
            self.assertIn("No Dart source files found under lib", check(root)["errors"])


if __name__ == "__main__":
    unittest.main()
