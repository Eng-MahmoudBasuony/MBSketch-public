import 'dart:convert';
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:path_drawing/path_drawing.dart';
import 'package:xml/xml.dart';

import '../../../core/rendering/svg_contours.dart';

import '../../../core/document/domain/project.dart';
import '../../../core/generation/domain/studio_design.dart';
import '../../design_profiles/domain/design_profile.dart';
import 'studio_composition.dart';
export 'studio_composition.dart';
export '../../../core/generation/domain/studio_design.dart';

const studioStyle = classicStudioStyle;
const studioCategories = [
  'people',
  'technology',
  'education',
  'business',
  'objects',
  'symbols',
  'nature',
  'health',
];
String studioHash(String value) =>
    sha256.convert(utf8.encode(value)).toString();
String searchText(String value) => value
    .toLowerCase()
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670ـ]'), '')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();
String checkedText(dynamic value, int max, {bool empty = false}) {
  if (value is! String ||
      value.length > max ||
      (!empty && value.trim().isEmpty)) {
    throw const FormatException('Invalid studio text');
  }
  return value.trim();
}

double checkedNumber(dynamic value, double min, double max) {
  if (value is! num || !value.isFinite || value < min || value > max) {
    throw const FormatException('Invalid studio geometry');
  }
  return value.toDouble();
}

Map<String, dynamic> object(dynamic value) {
  if (value is! Map) throw const FormatException('Invalid studio object');
  return Map<String, dynamic>.from(value);
}

List<dynamic> checkedList(dynamic value, int max) {
  if (value is! List || value.length > max) {
    throw const FormatException('Invalid studio list');
  }
  return value;
}

class StudioElement {
  StudioElement({
    required this.concept,
    required this.name,
    required this.nameAr,
    required this.category,
    required List<String> tags,
    required this.description,
    required this.kind,
    this.parent = -1,
    this.text = '',
    this.textRole = 'body',
    this.textColor = '#000000',
    this.assetId = '',
    this.x = .1,
    this.y = .1,
    this.width = .3,
    this.height = .3,
    this.seconds = 2,
  }) : tags = List.unmodifiable(tags);
  final String concept,
      name,
      nameAr,
      category,
      description,
      kind,
      text,
      textRole,
      textColor,
      assetId;
  final List<String> tags;
  final int parent;
  final double x, y, width, height, seconds;
  bool get isText => kind == 'text';
  String get query => '$concept $name $nameAr $description ${tags.join(' ')}';
  StudioElement withAsset(String id) =>
      StudioElement.fromJson({...toJson(), 'assetId': id});
  Map<String, dynamic> toJson() => {
    'parent': parent,
    'concept': concept,
    'name': name,
    'nameAr': nameAr,
    'category': category,
    'tags': tags,
    'description': description,
    'kind': kind,
    'text': text,
    'textRole': textRole,
    'textColor': textColor,
    'assetId': assetId,
    'x': x,
    'y': y,
    'width': width,
    'height': height,
    'seconds': seconds,
  };
  factory StudioElement.fromJson(Map<String, dynamic> j) {
    final parent = j['parent'] ?? -1;
    if (parent is! int || parent < -1 || parent > 31) {
      throw const FormatException('Invalid caption parent');
    }
    final concept = checkedText(j['concept'], 80);
    if (!RegExp(r'^[a-z][a-z0-9-]*$').hasMatch(concept)) {
      throw const FormatException('Invalid concept');
    }
    final role = j['textRole'] ?? 'body';
    final textColor = j['textColor'] ?? '#000000';
    if (!['title', 'body'].contains(role) ||
        textColor is! String ||
        !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(textColor)) {
      throw const FormatException('Invalid text style');
    }
    final category = checkedText(j['category'], 30);
    if (!studioCategories.contains(category) ||
        !['text', 'vector'].contains(j['kind'])) {
      throw const FormatException('Invalid element');
    }
    final x = checkedNumber(j['x'], 0, .98), y = checkedNumber(j['y'], 0, .98);
    final w = checkedNumber(j['width'], .02, 1),
        h = checkedNumber(j['height'], .02, 1);
    if (x + w > 1.001 || y + h > 1.001) {
      throw const FormatException('Element outside canvas');
    }
    return StudioElement(
      parent: parent,
      concept: concept,
      name: checkedText(j['name'], 100),
      nameAr: checkedText(j['nameAr'], 100),
      category: category,
      tags: checkedList(j['tags'], 16).map((e) => checkedText(e, 60)).toList(),
      description: checkedText(j['description'], 500),
      kind: j['kind'] as String,
      text: checkedText(j['text'], 200, empty: j['kind'] != 'text'),
      textRole: role as String,
      textColor: textColor,
      assetId: checkedText(j['assetId'], 80, empty: true),
      x: x,
      y: y,
      width: w,
      height: h,
      seconds: checkedNumber(j['seconds'], .2, 15),
    );
  }
}

class StudioScene {
  StudioScene({
    String? id,
    required this.title,
    required this.narration,
    required this.visual,
    required List<StudioElement> elements,
    this.layout = 'free',
    List<StudioLink> links = const [],
  }) : id = id ?? newId(),
       elements = List.unmodifiable(elements),
       links = List.unmodifiable(links);
  final String id, title, narration, visual, layout;
  final List<StudioLink> links;
  final List<StudioElement> elements;
  StudioScene withElements(List<StudioElement> items) => StudioScene(
    id: id,
    layout: layout,
    links: links,
    title: title,
    narration: narration,
    visual: visual,
    elements: items,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'narration': narration,
    'visual': visual,
    'layout': layout,
    'links': links.map((l) => l.toJson()).toList(),
    'elements': elements.map((e) => e.toJson()).toList(),
  };
  factory StudioScene.fromJson(
    Map<String, dynamic> j, {
    bool generated = false,
  }) {
    final elements = checkedList(j['elements'], 32);
    if (elements.isEmpty) throw const FormatException('Empty scene');
    final layout = j['layout'] ?? 'free';
    if (!studioLayouts.contains(layout)) {
      throw const FormatException('Invalid scene layout');
    }
    for (var i = 0; i < elements.length; i++) {
      final parent = object(elements[i])['parent'] ?? -1;
      if (parent is! int ||
          parent < -1 ||
          parent >= elements.length ||
          parent == i ||
          (parent >= 0 && object(elements[parent])['kind'] != 'vector')) {
        throw const FormatException('Invalid caption parent');
      }
    }
    return StudioScene(
      layout: layout as String,
      links: checkedList(
        j['links'] ?? [],
        24,
      ).map((v) => StudioLink.fromJson(v, elements.length)).toList(),
      id: generated ? null : checkedText(j['id'], 100),
      title: checkedText(j['title'], 150),
      narration: checkedText(j['narration'], 8000),
      visual: checkedText(j['visual'], 1000),
      elements: elements.map((value) {
        final e = object(value);
        // Legacy plans did not carry a text role. Preserve automatic typography,
        // but let the top heading respond to an explicit title-font selection.
        return StudioElement.fromJson({
          ...e,
          if (!e.containsKey('textRole') &&
              e['kind'] == 'text' &&
              e['y'] is num &&
              (e['y'] as num) < .25)
            'textRole': 'title',
        });
      }).toList(),
    );
  }
}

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

class StudioDocument {
  StudioDocument({
    this.script = '',
    this.brief = '',
    this.inputScript = '',
    this.inputBrief = '',
    this.summary = '',
    this.design = const StudioDesign(),
    this.plannedStyle = studioStyle,
    this.profile,
    this.plannedProfile,
    List<StudioScene> scenes = const [],
    Map<String, StudioAsset> assets = const {},
    Set<String> approved = const {},
  }) : scenes = List.unmodifiable(scenes),
       assets = Map.unmodifiable(assets),
       approved = Set.unmodifiable(approved);
  final String script, brief, inputScript, inputBrief, summary;
  final StudioDesign design;
  final String plannedStyle;
  final DesignProfile? profile, plannedProfile;
  StudioDesign get nextDesign => profile?.design ?? design;
  DesignProfile? get drawingProfile =>
      scenes.isEmpty ? profile : plannedProfile;
  String get drawingArtworkKey => drawingProfile?.artworkKey ?? drawingStyle;
  String get drawingStyle => scenes.isEmpty ? design.style : plannedStyle;
  final List<StudioScene> scenes;
  final Map<String, StudioAsset> assets;
  final Set<String> approved;
  StudioDocument copyWith({
    String? script,
    String? brief,
    String? inputScript,
    String? inputBrief,
    String? summary,
    StudioDesign? design,
    String? plannedStyle,
    DesignProfile? profile,
    bool clearProfile = false,
    DesignProfile? plannedProfile,
    List<StudioScene>? scenes,
    Map<String, StudioAsset>? assets,
    Set<String>? approved,
  }) => StudioDocument(
    script: script ?? this.script,
    brief: brief ?? this.brief,
    inputScript: inputScript ?? this.inputScript,
    inputBrief: inputBrief ?? this.inputBrief,
    summary: summary ?? this.summary,
    design: design ?? this.design,
    plannedStyle: plannedStyle ?? this.plannedStyle,
    profile: clearProfile ? null : profile ?? this.profile,
    plannedProfile: plannedProfile ?? this.plannedProfile,
    scenes: scenes ?? this.scenes,
    assets: assets ?? this.assets,
    approved: approved ?? this.approved,
  );
  StudioAsset? assetFor(StudioElement e) => assets[e.assetId];
  bool ready(StudioScene scene) =>
      scene.elements.every((e) => e.isText || assetFor(e) != null);
  Map<String, dynamic> toJson() => {
    'version': 1,
    'script': script,
    'brief': brief,
    'inputScript': inputScript,
    'inputBrief': inputBrief,
    'summary': summary,
    'design': design.toJson(),
    'plannedStyle': plannedStyle,
    if (profile != null) 'profile': profile!.toJson(),
    if (plannedProfile != null) 'plannedProfile': plannedProfile!.toJson(),
    'scenes': scenes.map((s) => s.toJson()).toList(),
    'assets': assets.values.map((a) => a.toJson()).toList(),
    'approved': approved.toList(),
  };
  factory StudioDocument.fromJson(Map<String, dynamic> j) {
    if (j['version'] != 1) throw const FormatException('Unsupported draft');
    final scenes = checkedList(
      j['scenes'],
      24,
    ).map((s) => StudioScene.fromJson(object(s))).toList();
    if (scenes.map((s) => s.id).toSet().length != scenes.length) {
      throw const FormatException('Duplicate scenes');
    }
    final assets = checkedList(
      j['assets'],
      768,
    ).map((a) => StudioAsset.fromJson(object(a)));
    return StudioDocument(
      inputScript: checkedText(
        j['inputScript'] ?? j['script'],
        24000,
        empty: true,
      ),
      inputBrief: checkedText(j['inputBrief'] ?? j['brief'], 2000, empty: true),
      script: checkedText(j['script'], 24000, empty: true),
      brief: checkedText(j['brief'], 2000, empty: true),
      summary: checkedText(j['summary'], 2000, empty: true),
      design: StudioDesign.fromJson(j['design']),
      profile: j['profile'] == null
          ? null
          : DesignProfile.fromJson(j['profile']),
      plannedProfile: j['plannedProfile'] == null
          ? null
          : DesignProfile.fromJson(j['plannedProfile']),
      plannedStyle: studioStyles.contains(j['plannedStyle'] ?? studioStyle)
          ? j['plannedStyle'] as String? ?? studioStyle
          : throw const FormatException('Invalid studio style'),
      scenes: scenes,
      assets: {for (final a in assets) a.id: a},
      approved: checkedList(j['approved'], 24)
          .map((s) => checkedText(s, 100))
          .where((id) => scenes.any((s) => s.id == id))
          .toSet(),
    );
  }
  Scene buildScene(StudioScene scene, Size size) {
    if (!ready(scene)) throw const FormatException('Missing assets');
    return Scene(
      id: scene.id,
      name: scene.title,
      holdDuration: scene.layout == 'free' ? 0 : 2,
      sourceJson: {
        'MBSketchStudio': {
          'script': script,
          'brief': brief,
          'summary': summary,
          'narration': scene.narration,
          'visual': scene.visual,
          'style': drawingStyle,
          if (drawingProfile != null) 'designProfile': drawingProfile!.toJson(),
        },
      },
      graphics: [
        for (final e in scene.elements) ...[
          Graphic(
            id: '${scene.id}-element-${scene.elements.indexOf(e)}',
            name: e.name,
            fontSize: scene.layout == 'free'
                ? 32
                : e.textRole == 'title'
                ? 48
                : 24,
            languageFonts: e.isText
                ? (e.textRole == 'title'
                      ? design.titleLanguages
                      : design.bodyLanguages)
                : const TextLanguageFonts(),
            svg: e.isText ? null : assetFor(e)!.svg,
            text: e.isText ? e.text : null,
            font: e.isText
                ? (e.textRole == 'title' ? design.titleFont : design.bodyFont)
                      .familyFor(e.text)
                : 'Noto Sans',
            fontData:
                e.isText &&
                    (e.textRole == 'title' ? design.titleFont : design.bodyFont)
                        .data
                        .isNotEmpty
                ? (e.textRole == 'title' ? design.titleFont : design.bodyFont)
                      .data
                : null,
            color: e.isText
                ? int.parse('ff${e.textColor.substring(1)}', radix: 16)
                : 0xff000000,
            x: e.x * size.width,
            y: e.y * size.height,
            width: e.width * size.width,
            height: e.height * size.height,
            duration: e.seconds,
            sourceJson: {
              if (scene.layout != 'free') 'FlutterContentAlignment': 'center',
              if (!e.isText && scene.layout != 'free')
                'StudioNaturalAspect': assetFor(e)!.naturalAspect,
              'StudioAssetId': e.assetId,
              'StudioConcept': e.concept,
            },
          ),
          for (final link in scene.links.indexed.where(
            (l) =>
                (l.$2.from > l.$2.to ? l.$2.from : l.$2.to) ==
                scene.elements.indexOf(e),
          ))
            Graphic(
              id: '${scene.id}-link-${link.$1}',
              name: 'Connection',
              duration: .7,
              svg: '<svg width="1" height="1"><path d="M0 0 L1 1"/></svg>',
              sourceJson: {
                'FlutterConnection': {
                  'from': '${scene.id}-element-${link.$2.from}',
                  'to': '${scene.id}-element-${link.$2.to}',
                  'arrow': link.$2.arrow,
                },
              },
            ),
        ],
      ],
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
