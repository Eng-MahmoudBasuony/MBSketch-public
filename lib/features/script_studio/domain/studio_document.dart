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

part 'studio_scene.dart';
part 'studio_asset.dart';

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
