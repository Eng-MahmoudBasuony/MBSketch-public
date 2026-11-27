import 'package:xml/xml.dart';

/// SVG presentation attributes, inherited paint and simple stylesheet selectors.
/// Unsupported selectors are reported rather than silently treated as supported.
class SvgStyles {
  SvgStyles(XmlDocument doc, this.warnings) {
    for (final sheet in doc.findAllElements('style')) {
      final css = sheet.innerText.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
      for (final block in RegExp(r'([^{}]+)\{([^{}]*)\}').allMatches(css)) {
        for (final selector in block[1]!.split(',')) {
          final s = selector.trim();
          if (!RegExp(r'^(\*|[\w-]+)?([.#][\w-]+)*$').hasMatch(s) ||
              s.isEmpty) {
            warnings.add(
              'Complex CSS selector requires reference validation: $s',
            );
            continue;
          }
          rules.add((s, declarations(block[2]!)));
        }
      }
    }
  }
  final Set<String> warnings;
  final List<(String, Map<String, String>)> rules = [];
  static Map<String, String> declarations(String text) {
    final result = <String, String>{};
    for (final entry in text.split(';')) {
      final i = entry.indexOf(':');
      if (i > 0) {
        result[entry.substring(0, i).trim().toLowerCase()] = entry
            .substring(i + 1)
            .trim();
      }
    }
    return result;
  }

  static const inherited = {
    'fill',
    'fill-opacity',
    'fill-rule',
    'stroke',
    'stroke-width',
    'stroke-opacity',
    'stroke-linecap',
    'stroke-linejoin',
    'stroke-miterlimit',
    'visibility',
  };
  Map<String, String> resolve(XmlElement e, Map<String, String> parent) {
    final out = {
      for (final k in inherited)
        if (parent.containsKey(k)) k: parent[k]!,
    };
    final attrs = {for (final a in e.attributes) a.name.local: a.value};
    final priorities = <String, int>{};
    void apply(Map<String, String> values, int specificity) {
      for (final entry in values.entries) {
        final important = RegExp(r'\s*!important\s*$', caseSensitive: false);
        final rank =
            specificity + (important.hasMatch(entry.value) ? 1000000 : 0);
        if (rank >= (priorities[entry.key] ?? -1)) {
          out[entry.key] = entry.value.replaceFirst(important, '').trim();
          priorities[entry.key] = rank;
        }
      }
    }

    apply(attrs, 0);
    final applicable = rules.indexed.where((r) => matches(e, r.$2.$1)).toList()
      ..sort((a, b) {
        final d = specificity(a.$2.$1).compareTo(specificity(b.$2.$1));
        return d == 0 ? a.$1.compareTo(b.$1) : d;
      });
    for (final r in applicable) {
      apply(r.$2.$2, specificity(r.$2.$1) + 1);
    }
    apply(declarations(e.getAttribute('style') ?? ''), 10000);
    for (final key in out.keys.toList()) {
      if (out[key] == 'inherit') {
        if (parent.containsKey(key)) {
          out[key] = parent[key]!;
        } else {
          out.remove(key);
        }
      }
    }
    return out;
  }

  int specificity(String s) =>
      RegExp('#').allMatches(s).length * 100 +
      RegExp(r'\.').allMatches(s).length * 10 +
      (RegExp(r'^[\w-]').hasMatch(s) ? 1 : 0);
  bool matches(XmlElement e, String s) {
    final tag = RegExp(r'^[\w-]+').firstMatch(s)?.group(0);
    if (tag != null && tag != e.name.local) return false;
    for (final m in RegExp(r'([.#])([\w-]+)').allMatches(s)) {
      if (m[1] == '#' && e.getAttribute('id') != m[2]) return false;
      if (m[1] == '.' &&
          !(e.getAttribute('class') ?? '')
              .split(RegExp(r'\s+'))
              .contains(m[2])) {
        return false;
      }
    }
    return true;
  }
}
