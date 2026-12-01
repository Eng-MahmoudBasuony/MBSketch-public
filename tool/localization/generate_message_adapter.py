"""Generate typed keys and the explicit legacy boundary from ARB metadata.

ARB resources are the only translation source. The legacy adapter contains no
translated wording: existing application/status/asset/presentation label strings
select a typed generated key, while unknown user content passes through exactly.
New static UI calls use AppLocalizations or AppString, never this boundary.
"""
import argparse
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
HEADER = '// GENERATED CODE - DO NOT MODIFY BY HAND.\n// Source: lib/l10n/arb/app_en.arb metadata.\n\n'


def unique_pairs(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError('Duplicate ARB key: ' + key)
        result[key] = value
    return result


def read(path):
    return json.loads(path.read_text(), object_pairs_hook=unique_pairs)


def dart_string(value):
    return json.dumps(value, ensure_ascii=False).replace('$', r'\$')


def resources(root):
    english = read(root / 'lib/l10n/arb/app_en.arb')
    arabic = read(root / 'lib/l10n/arb/app_ar.arb')
    keys = [key for key in english if not key.startswith('@')]
    if set(keys) != {key for key in arabic if not key.startswith('@')}:
        raise ValueError('EN/AR resources differ')
    result = []
    legacy = set()
    for key in keys:
        if re.fullmatch('[a-z][A-Za-z0-9]*', key) is None:
            raise ValueError('Use a semantic camelCase resource ID: ' + key)
        metadata = english.get('@' + key)
        if not isinstance(metadata, dict) or not isinstance(metadata.get('x-legacyKey'), str):
            raise ValueError('Missing original message identity: ' + key)
        if not english[key] or not arabic[key]:
            raise ValueError('Empty translated resource: ' + key)
        placeholders = metadata.get('placeholders', {})
        for name, attributes in placeholders.items():
            if attributes.get('type') not in {'Object', 'num'}:
                raise ValueError('Unsupported typed adapter placeholder: ' + key + '.' + name)
        if metadata.get('x-legacyBridge'):
            if metadata['x-legacyKey'] in legacy:
                raise ValueError('Ambiguous legacy boundary message: ' + metadata['x-legacyKey'])
            legacy.add(metadata['x-legacyKey'])
        result.append((key, metadata, list(placeholders)))
    return result


def generated_files(entries):
    enum = HEADER + "import 'app_localizations.dart';\n\n"
    enum += '/// Stable typed identifiers for const interface widgets.\nenum AppString {\n'
    enum += ''.join('  ' + key + ',\n' for key, _, _ in entries).rstrip(',\n') + ';\n\n'
    enum += '  String resolve(\n    AppLocalizations localizations, [\n    Map<String, Object> arguments = const {},\n  ]) => switch (this) {\n'
    for key, metadata, names in entries:
        call = 'localizations.' + key
        if names:
            parameters = [
                f'_legacyNumber(arguments[{dart_string(name)}], {dart_string(name)})'
                if metadata['placeholders'][name]['type'] == 'num' else
                f'arguments[{dart_string(name)}] ?? {dart_string("{" + name + "}")}' for name in names]
            call += '(' + ', '.join(parameters) + ')'
        enum += '    AppString.' + key + ' => ' + call + ',\n'
    enum += '  };\n}\n'
    if any(meta.get('placeholders', {}).get(name, {}).get('type') == 'num'
           for _, meta, names in entries for name in names):
        enum += '''
/// Coercion belongs only at the existing Object-based compatibility boundary.
num _legacyNumber(Object? value, String placeholder) {
  if (value is num && value.isFinite) return value;
  final parsed = value is String ? num.tryParse(value) : null;
  if (parsed != null && parsed.isFinite) return parsed;
  throw ArgumentError.value(value, placeholder, 'Expected a finite number');
}
'''

    adapter = HEADER + "import 'app_localizations.dart';\nimport 'app_string.dart';\n\n"
    adapter += 'const _existingMessageKeys = <String, AppString>{\n'
    for key, metadata, _ in entries:
        if metadata.get('x-legacyBridge'):
            adapter += '  ' + dart_string(metadata['x-legacyKey']) + ': AppString.' + key + ',\n'
    adapter += '};\n\n'
    adapter += '''/// Compatibility only for existing application/status/asset/label boundaries.
/// Unknown content is neither translated nor interpolated.
String localizeLegacyMessage(
  AppLocalizations localizations,
  String message, [
  Map<String, Object> arguments = const {},
]) => _existingMessageKeys[message]?.resolve(localizations, arguments) ?? message;
'''
    return {'app_string.dart': enum, 'legacy_message_adapter.dart': adapter}


def migration_index(entries):
    by_legacy, by_inline, grouped = {}, {}, {}
    for key, metadata, names in entries:
        english = metadata['x-legacyKey']
        entry = {'id': key, 'placeholders': names}
        if metadata.get('x-legacyDictionary'):
            if english in by_legacy:
                raise ValueError('Duplicate legacy dictionary identity: ' + english)
            by_legacy[english] = entry
        grouped.setdefault(english, []).append(key)
    for key, metadata, names in entries:
        english = metadata['x-legacyKey']
        entry = {'id': key, 'placeholders': names}
        by_legacy.setdefault(english, entry)
        for token in metadata.get('x-inlineTokens', []):
            if token in by_inline:
                raise ValueError('Duplicate inline message token: ' + token)
            by_inline[token] = {**entry, 'english': english}
    return {'byLegacy': by_legacy, 'byInlineToken': by_inline, 'byInline': by_inline,
            'collisions': [{'english': text, 'ids': keys, 'resolution': 'Original dictionary key retains byLegacy; context-specific inline tokens select their own ID.'}
                           for text, keys in grouped.items() if len(keys) > 1],
            'duplicates': [], 'statistics': {'messages': len(entries), 'byLegacy': len(by_legacy),
             'inlineTokens': len(by_inline), 'legacyDictionaryMessages': sum(bool(meta.get('x-legacyDictionary')) for _, meta, _ in entries)}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--dart', default='dart')
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--index', type=Path, help='Optional ignored machine-readable migration index')
    args = parser.parse_args()
    entries = resources(args.root)
    destination = args.root / 'lib/l10n/generated'
    failures = []
    for name, source in generated_files(entries).items():
        formatted = subprocess.run([args.dart, 'format', '--output=show', '--summary=none'],
                                   input=source, text=True, capture_output=True, check=True).stdout
        target = destination / name
        if args.check:
            if not target.is_file() or target.read_text() != formatted:
                failures.append(str(target))
        else:
            destination.mkdir(parents=True, exist_ok=True)
            target.write_text(formatted)
    if args.index:
        content = json.dumps(migration_index(entries), ensure_ascii=False, indent=2) + '\n'
        if args.check:
            if not args.index.is_file() or args.index.read_text() != content:
                failures.append(str(args.index))
        else:
            args.index.parent.mkdir(parents=True, exist_ok=True)
            args.index.write_text(content)
    if failures:
        print('Generated localization files are stale: ' + ', '.join(failures), file=sys.stderr)
        return 1
    print(('Checked' if args.check else 'Generated') + f' {len(entries)} typed messages from ARB metadata.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
