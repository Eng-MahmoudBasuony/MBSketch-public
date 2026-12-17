import 'package:flutter/material.dart';

import '../../../../core/document/domain/project.dart';

class FormattedTextController extends TextEditingController {
  FormattedTextController(Graphic graphic)
    : runs = graphic.formatRuns.toList(),
      bold = graphic.bold,
      italic = graphic.italic,
      underline = graphic.underline,
      strike = graphic.strike,
      _previous = graphic.text ?? '',
      super(text: graphic.text ?? '') {
    addListener(_changed);
  }
  List<TextFormatRun> runs;
  bool bold, italic, underline, strike;
  String _previous;
  void _changed() {
    if (text != _previous) {
      runs = rebaseTextRuns(_previous, text, runs);
      _previous = text;
    }
  }

  bool get hasRange => selection.isValid && !selection.isCollapsed;

  TextFormatRun? get selectedStyle {
    if (!hasRange) return null;
    return resolveTextRuns(
          text,
          runs,
          bold: bold,
          italic: italic,
          underline: underline,
          strike: strike,
        )
        .where(
          (r) =>
              r.start <= selection.start &&
              selection.start < r.start + r.length,
        )
        .firstOrNull;
  }

  void applyColor(int color) {
    if (hasRange) _apply('color', false, color);
  }

  void apply(String property, bool enabled) => _apply(property, enabled, null);

  void _apply(String property, bool enabled, int? color) {
    final from = hasRange ? selection.start : 0;
    final to = hasRange ? selection.end : text.length;
    final resolved = resolveTextRuns(
      text,
      runs,
      bold: bold,
      italic: italic,
      underline: underline,
      strike: strike,
    );
    for (final r in resolved) {
      final start = r.start > from ? r.start : from,
          end = r.start + r.length < to ? r.start + r.length : to;
      if (end <= start) continue;
      runs.add(
        TextFormatRun(
          start: start,
          length: end - start,
          bold: property == 'bold' ? enabled : r.bold,
          italic: property == 'italic' ? enabled : r.italic,
          underline: property == 'underline' ? enabled : r.underline,
          strike: property == 'strike' ? enabled : r.strike,
          color: color ?? r.color,
        ),
      );
    }
    if (from == 0 && to == text.length) {
      switch (property) {
        case 'bold':
          bold = enabled;
        case 'italic':
          italic = enabled;
        case 'underline':
          underline = enabled;
        case 'strike':
          strike = enabled;
      }
    }
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    return TextSpan(
      style: style,
      children: [
        for (final r in resolveTextRuns(
          text,
          runs,
          bold: bold,
          italic: italic,
          underline: underline,
          strike: strike,
        ))
          TextSpan(
            text: text.substring(r.start, r.start + r.length),
            style: TextStyle(
              color: r.color == null ? null : Color(r.color!),
              fontWeight: r.bold ? FontWeight.bold : FontWeight.normal,
              fontStyle: r.italic ? FontStyle.italic : FontStyle.normal,
              decoration: TextDecoration.combine([
                if (r.underline) TextDecoration.underline,
                if (r.strike) TextDecoration.lineThrough,
                if (withComposing &&
                    value.composing.isValid &&
                    !value.composing.isCollapsed &&
                    r.start < value.composing.end &&
                    r.start + r.length > value.composing.start)
                  TextDecoration.underline,
              ]),
            ),
          ),
      ],
    );
  }
}
