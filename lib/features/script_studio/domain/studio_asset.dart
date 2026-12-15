part of 'studio_document.dart';

String _profileKey(dynamic value, dynamic style) {
  if (value is! String ||
      (value.isNotEmpty &&
          !RegExp(
            '^${RegExp.escape('$style')}:'
            r'[a-f0-9]{64}$',
          ).hasMatch(value))) {
    throw const FormatException('Invalid asset profile identity');
  }
  return value;
}

class StudioAsset {
  StudioAsset({
    required this.element,
    required this.svg,
    required this.id,
    this.style = studioStyle,
    this.model = '',
    this.createdAt = '',
    this.profileKey = '',
  });
  final StudioElement element;
  final String svg, id, style, model, createdAt, profileKey;
  String get artworkKey => profileKey.isEmpty ? style : profileKey;
  late final Rect naturalBounds = _naturalBounds(svg);
  late final double naturalAspect = _renderedAspect(svg);
  static double _renderedAspect(String svg) {
    Rect? paint;
    final parsed = SvgContours.parse(
      svg,
      onBounds: (_, bounds) {
        paint = paint?.expandToInclude(bounds) ?? bounds;
      },
    );
    if (parsed.$2.isEmpty && paint != null && paint!.height > 0) {
      return paint!.width / paint!.height;
    }
    final root = XmlDocument.parse(svg).rootElement;
    final w = double.tryParse(root.getAttribute('width') ?? '') ?? 100;
    final h = double.tryParse(root.getAttribute('height') ?? '') ?? 100;
    return h <= 0 ? 1 : w / h;
  }

  static Rect _naturalBounds(String svg) {
    Rect? bounds;
    for (final match in RegExp(
      r'<path d="([^"]+)"[^>]*stroke-width="([0-9.]+)"',
    ).allMatches(svg)) {
      final rect = parseSvgPathData(match[1]!)
          .getBounds()
          .inflate(double.parse(match[2]!) / 2);
      bounds = bounds == null ? rect : bounds.expandToInclude(rect);
    }
    return bounds == null || bounds.height <= 0
        ? const Rect.fromLTWH(0, 0, 100, 100)
        : bounds;
  }

  Map<String, dynamic> get summary => {
    'id': id,
    'concept': element.concept,
    'name': element.name,
    'nameAr': element.nameAr,
    'category': element.category,
    'tags': element.tags,
    'description': element.description,
    'style': style,
  };
  Map<String, dynamic> toJson() => {
    'id': id,
    'element': element.toJson(),
    'svg': svg,
    'style': style,
    'model': model,
    'createdAt': createdAt,
    if (profileKey.isNotEmpty) 'profileKey': profileKey,
  };
  factory StudioAsset.fromJson(Map<String, dynamic> j) {
    final svg = checkedText(j['svg'], 100000);
    final id = checkedText(j['id'], 80);
    final style = j['style'];
    final profileKey = _profileKey(j['profileKey'] ?? '', style);
    final identity = profileKey.isEmpty ? style : profileKey;
    if (!studioStyles.contains(style) || id != studioHash('$identity\n$svg')) {
      throw const FormatException('Invalid asset identity');
    }
    return StudioAsset(
      element: StudioElement.fromJson(object(j['element'])),
      svg: svg,
      id: id,
      style: style as String,
      profileKey: profileKey,
      model: checkedText(j['model'] ?? '', 100, empty: true),
      createdAt: checkedText(j['createdAt'] ?? '', 100, empty: true),
    );
  }
  factory StudioAsset.fromDrawing(
    StudioElement element,
    Map<String, dynamic> result, {
    String model = '',
    String style = studioStyle,
    String profileKey = '',
  }) {
    _profileKey(profileKey, style);
    if (!studioStyles.contains(style)) {
      throw const FormatException('Invalid studio style');
    }
    final paths = checkedList(result['paths'], 128);
    if (paths.isEmpty) throw const FormatException('Empty drawing');
    final body = StringBuffer();
    for (final value in paths) {
      final p = object(value);
      final d = checkedText(p['d'], 6000);
      if (!RegExp(r'^[MmLlHhVvCcSsQqTtAaZz0-9eE+.,\s-]+$').hasMatch(d)) {
        throw const FormatException('Invalid path');
      }
      final path = parseSvgPathData(d);
      final bounds = path.getBounds();
      if (!bounds.isFinite ||
          bounds.left < -5 ||
          bounds.top < -5 ||
          bounds.right > 105 ||
          bounds.bottom > 105 ||
          path.computeMetrics().isEmpty) {
        throw const FormatException('Path outside drawing');
      }
      String color(dynamic c) {
        final s = checkedText(c, 7);
        if (s != 'none' && !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(s)) {
          throw const FormatException('Invalid color');
        }
        return s;
      }

      final stroke = color(p['stroke']), fill = color(p['fill']);
      if (stroke == 'none' && fill == 'none') {
        throw const FormatException('Invisible path');
      }
      final width = checkedNumber(p['width'], .3, 6);
      body.write(
        '<path d="$d" stroke="$stroke" fill="$fill" stroke-width="$width" stroke-linecap="round" stroke-linejoin="round"/>',
      );
    }
    final svg =
        '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">$body</svg>';
    if (svg.length > 100000) throw const FormatException('Drawing too complex');
    return StudioAsset(
      element: element,
      svg: svg,
      id: studioHash('${profileKey.isEmpty ? style : profileKey}\n$svg'),
      style: style,
      profileKey: profileKey,
      model: model,
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );
  }
}

List<StudioAsset> searchAssets(
  Iterable<StudioAsset> assets,
  String query, {
  int limit = 8,
  String style = studioStyle,
}) {
  final tokens = searchText(query)
      .split(' ')
      .where((t) => t.length > 1)
      .toSet();
  final ranked = <(int, StudioAsset)>[];
  for (final a in assets.where((a) => a.style == style)) {
    final words = searchText(a.element.query).split(' ').toSet();
    final score = tokens.where(words.contains).length;
    if (score > 0 || tokens.isEmpty) ranked.add((score, a));
  }
  ranked.sort(
    (a, b) => a.$1 == b.$1
        ? a.$2.element.name.compareTo(b.$2.element.name)
        : b.$1.compareTo(a.$1),
  );
  return ranked.take(limit).map((e) => e.$2).toList();
}
