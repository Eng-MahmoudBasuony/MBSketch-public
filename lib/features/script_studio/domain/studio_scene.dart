part of 'studio_document.dart';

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
