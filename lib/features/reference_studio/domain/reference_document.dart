import 'animation/reference_animation_checkpoint.dart';

import 'dart:convert';
import 'dart:ui';
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';

import '../../../core/document/domain/project.dart';
import 'reference_cutout_geometry.dart';
import '../../design_profiles/domain/design_profile.dart';
import 'reference_scene_repair.dart';
import '../../../core/document/domain/raster_artwork.dart';
import '../../technical_studio/domain/technical_board.dart';
import '../../technical_studio/domain/technical_board_geometry.dart';

class ReferencePart {
  const ReferencePart({
    required this.id,
    required this.name,
    required this.crop,
    this.originalCrop,
    this.image,
    this.candidate,
    this.svg,
    this.svgCandidate,
    this.cutoutSource,
    this.contours = const [],
    this.automaticContours = false,
  });
  final String id, name;
  final Rect crop;
  final Rect? originalCrop;
  final String? cutoutSource;
  final List<List<Offset>> contours;
  final bool automaticContours;
  final String? image, candidate;
  final String? svg, svgCandidate;
  ReferencePart propose(String png) => ReferencePart(
    id: id,
    name: name,
    crop: crop,
    originalCrop: originalCrop,
    cutoutSource: cutoutSource,
    contours: contours,
    automaticContours: automaticContours,
    image: image,
    candidate: png,
    svg: svg,
    svgCandidate: svgCandidate,
  );
  ReferencePart accept() => ReferencePart(
    id: id,
    name: name,
    crop: crop,
    originalCrop: originalCrop,
    image: candidate ?? image,
  );
  ReferencePart proposeSvg(String value) => ReferencePart(
    id: id,
    name: name,
    crop: crop,
    originalCrop: originalCrop,
    cutoutSource: cutoutSource,
    contours: contours,
    automaticContours: automaticContours,
    image: image,
    candidate: candidate,
    svg: svg,
    svgCandidate: value,
  );
  ReferencePart acceptSvg() => ReferencePart(
    id: id,
    name: name,
    crop: crop,
    originalCrop: originalCrop,
    cutoutSource: cutoutSource,
    contours: contours,
    automaticContours: automaticContours,
    image: image,
    candidate: candidate,
    svg: svgCandidate ?? svg,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'crop': [crop.left, crop.top, crop.width, crop.height],
    if (originalCrop != null)
      'originalCrop': [
        originalCrop!.left,
        originalCrop!.top,
        originalCrop!.width,
        originalCrop!.height,
      ],
    'image': image,
    'candidate': candidate,
    if (cutoutSource != null) 'cutoutSource': cutoutSource,
    if (contours.isNotEmpty) 'contours': cutoutJson(contours),
    if (automaticContours) 'automaticContours': true,
    if (svg != null) 'svg': svg,
    if (svgCandidate != null) 'svgCandidate': svgCandidate,
  };
  factory ReferencePart.fromJson(Map<String, dynamic> j) => ReferencePart(
    id: j['id'] as String,
    name: j['name'] as String,
    crop: rasterCrop(j),
    originalCrop: j['originalCrop'] is List
        ? rasterCrop({'crop': j['originalCrop']})
        : null,
    image: j['image'] as String?,
    candidate: j['candidate'] as String?,
    svg: j['svg'] as String?,
    svgCandidate: j['svgCandidate'] as String?,
    cutoutSource: j['cutoutSource'] as String?,
    contours: readCutoutContours(j['contours']),
    automaticContours: j['automaticContours'] == true,
  );
}

class ReferenceBoard {
  ReferenceBoard({
    String? id,
    required this.title,
    required this.prompt,
    this.profile,
    this.sourceScript,
    this.narration,
    this.cutoutSignature,
    this.wholeSvg,
    this.image,
    this.candidate,
    this.approved = false,
    this.independentAnimation = false,
    this.independentCandidate = false,
    this.editableScene,
    this.editableCandidate,
    List<ReferencePart> parts = const [],
  }) : id = id ?? newId(),
       parts = List.unmodifiable(parts);
  final String id, title, prompt;
  final DesignProfile? profile;
  final String? sourceScript, narration, wholeSvg, cutoutSignature;
  final String? image, candidate;
  final bool approved, independentAnimation, independentCandidate;

  /// Native technical candidates use the PNG only as a derived preview. The
  /// actual committed content is the ordinary editable scene, never its pixels.
  final Scene? editableScene, editableCandidate;
  final List<ReferencePart> parts;
  ReferenceBoard copyWith({
    String? cutoutSignature,
    String? image,
    String? candidate,
    bool clearCandidate = false,
    String? wholeSvg,
    bool clearWholeSvg = false,
    bool? approved,
    bool? independentAnimation,
    bool? independentCandidate,
    List<ReferencePart>? parts,
    Scene? editableScene,
    Scene? editableCandidate,
    bool clearEditableCandidate = false,
    bool clearEditableScene = false,
  }) => ReferenceBoard(
    id: id,
    profile: profile,
    title: title,
    prompt: prompt,
    sourceScript: sourceScript,
    narration: narration,
    cutoutSignature: cutoutSignature ?? this.cutoutSignature,
    wholeSvg: clearWholeSvg ? null : wholeSvg ?? this.wholeSvg,
    image: image ?? this.image,
    candidate: clearCandidate ? null : candidate ?? this.candidate,
    approved: approved ?? this.approved,
    independentAnimation: independentAnimation ?? this.independentAnimation,
    independentCandidate: independentCandidate ?? this.independentCandidate,
    parts: parts ?? this.parts,
    editableScene: clearEditableScene
        ? null
        : editableScene ?? this.editableScene,
    editableCandidate: clearEditableCandidate
        ? null
        : editableCandidate ?? this.editableCandidate,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'prompt': prompt,
    if (profile != null) 'designProfile': profile!.toJson(),
    if (sourceScript != null) 'sourceScript': sourceScript,
    if (narration != null) 'narration': narration,
    if (cutoutSignature != null) 'cutoutSignature': cutoutSignature,
    if (wholeSvg != null) 'wholeSvg': wholeSvg,
    'image': image,
    'candidate': candidate,
    'approved': approved,
    if (independentAnimation) 'independentAnimation': true,
    if (independentCandidate) 'independentCandidate': true,
    'parts': parts.map((p) => p.toJson()).toList(),
    if (editableScene != null) 'editableScene': editableScene!.toJson(),
    if (editableCandidate != null)
      'editableCandidate': editableCandidate!.toJson(),
  };
  factory ReferenceBoard.fromJson(Map<String, dynamic> j) => ReferenceBoard(
    id: j['id'] as String,
    title: j['title'] as String,
    prompt: j['prompt'] as String,
    profile: j['designProfile'] == null
        ? null
        : DesignProfile.fromJson(j['designProfile']),
    sourceScript: j['sourceScript'] as String?,
    narration: j['narration'] as String?,
    cutoutSignature: j['cutoutSignature'] as String?,
    wholeSvg: j['wholeSvg'] as String?,
    image: j['image'] as String?,
    candidate: j['candidate'] as String?,
    approved: j['approved'] == true,
    independentAnimation: j['independentAnimation'] == true,
    independentCandidate: j['independentCandidate'] == true,
    editableScene: _editableScene(j['editableScene']),
    editableCandidate: _editableScene(j['editableCandidate']),
    parts: (j['parts'] as List? ?? [])
        .map((p) => ReferencePart.fromJson(Map<String, dynamic>.from(p)))
        .toList(),
  );
  Scene toScene(Size canvas, String reference) {
    final scene = _toScene(canvas, reference);
    if (profile == null) return scene;
    return scene.copyWith(
      sourceJson: {
        ...scene.sourceJson,
        'MBSketchStudio': {
          'designProfile': profile!.toJson(),
          'style': profile!.design.style,
        },
      },
    );
  }

  Scene _toScene(Size canvas, String reference) {
    if (!approved || image == null) throw StateError('Approve board first');
    final editable = editableScene;
    if (editable != null) {
      if (!supportsTechnicalCanvas(canvas)) {
        throw const FormatException(technicalCanvasMessage);
      }
      final metadata = editable.sourceJson[technicalBoardKey] as Map;
      final original = metadata['canvas'] as List;
      final width = (original[0] as num).toDouble(),
          height = (original[1] as num).toDouble();
      final scale = math.min(canvas.width / width, canvas.height / height);
      final origin = Offset(
        (canvas.width - width * scale) / 2,
        (canvas.height - height * scale) / 2,
      );
      return editable.copyWith(
        sourceJson: {
          ...editable.sourceJson,
          'FlutterVisualReference': reference,
          referenceBoardKey: id,
          technicalBoardKey: {
            ...metadata,
            'canvas': [canvas.width, canvas.height],
          },
        },
        graphics: scale == 1 && origin == Offset.zero
            ? editable.graphics
            : [
                for (final graphic in editable.graphics)
                  graphic.copyWith(
                    x: origin.dx + graphic.x * scale,
                    y: origin.dy + graphic.y * scale,
                    width: graphic.width * scale,
                    height: graphic.height * scale,
                  ),
              ],
      );
    }
    final header = ByteData.sublistView(rasterBytes({'png': image!}));
    final ratio = header.getUint32(16) / header.getUint32(20);
    final width = math.min(canvas.width, canvas.height * ratio);
    final height = width / ratio;
    final origin = Offset(
      (canvas.width - width) / 2,
      (canvas.height - height) / 2,
    );
    final sources = parts.isEmpty
        ? [
            ReferencePart(
              id: 'whole',
              svg: wholeSvg,
              name: title,
              crop: const Rect.fromLTWH(0, 0, 1, 1),
            ),
          ]
        : parts;
    final revision = sha256
        .convert(
          utf8.encode(
            jsonEncode({
              'image': image,
              if (parts.isEmpty && wholeSvg != null) 'wholeSvg': wholeSvg,
              'parts': [
                for (final p in parts)
                  {
                    'id': p.id,
                    'name': p.name,
                    'crop': [
                      p.crop.left,
                      p.crop.top,
                      p.crop.width,
                      p.crop.height,
                    ],
                    'image': p.image,
                    'svg': p.svg,
                  },
              ],
            }),
          ),
        )
        .toString()
        .substring(0, 16);
    return Scene(
      id: '$id-$revision',
      name: title,
      holdDuration: 2,
      sourceJson: {'FlutterVisualReference': reference},
      graphics: [
        for (final p in sources)
          Graphic(
            id: '$id-${p.id}',
            name: p.name,
            svg: p.svg,
            x: origin.dx + p.crop.left * width,
            y: origin.dy + p.crop.top * height,
            width: p.crop.width * width,
            height: p.crop.height * height,
            duration: 2,
            sourceJson: {
              if (p.originalCrop != null)
                'FlutterReferenceCropRepair': {
                  'original': [
                    p.originalCrop!.left,
                    p.originalCrop!.top,
                    p.originalCrop!.width,
                    p.originalCrop!.height,
                  ],
                  'repaired': [
                    p.crop.left,
                    p.crop.top,
                    p.crop.width,
                    p.crop.height,
                  ],
                },
              if (p.svg != null)
                'FlutterReferenceSource': {
                  'png': p.image ?? image,
                  'crop': p.image != null
                      ? [0, 0, 1, 1]
                      : [p.crop.left, p.crop.top, p.crop.width, p.crop.height],
                },
              if (p.svg == null)
                rasterArtworkKey: {
                  'png': p.image ?? image,
                  'crop': p.image != null
                      ? [0, 0, 1, 1]
                      : [p.crop.left, p.crop.top, p.crop.width, p.crop.height],
                },
            },
          ),
      ],
    );
  }
}

Scene? _editableScene(dynamic value) {
  if (value == null) return null;
  if (value is! Map) throw const FormatException('Invalid editable board');
  final scene = Scene.fromJson(Map<String, dynamic>.from(value));
  final metadata = scene.sourceJson[technicalBoardKey];
  final canvas = metadata is Map ? metadata['canvas'] : null;
  if (metadata is! Map ||
      metadata['version'] != 1 ||
      !const ['file', 'code', 'device', 'error'].contains(metadata['kind']) ||
      canvas is! List ||
      canvas.length != 2 ||
      canvas.any((n) => n is! num || !n.isFinite || n <= 0) ||
      scene.audioClips.isNotEmpty ||
      scene.cameras.isNotEmpty ||
      scene.graphics.isEmpty ||
      scene.graphics.length > 100 ||
      scene.graphics.map((g) => g.id).toSet().length != scene.graphics.length ||
      scene.graphics.any(
        (g) => (g.text == null) == (g.svg == null) || rasterArtwork(g) != null,
      )) {
    throw const FormatException('Invalid editable board');
  }
  return scene;
}

class ReferenceDocument {
  ReferenceDocument({
    this.reference,
    this.animationPreparation,
    this.profile,
    this.referenceName = '',
    this.script = '',
    this.requestedSceneCount = 0,
    this.sceneTransition = 0,
    this.technicalStyle = false,
    List<ReferenceBoard> boards = const [],
  }) : boards = List.unmodifiable(boards);
  final ReferenceAnimationCheckpoint? animationPreparation;
  final String? reference;
  final DesignProfile? profile;
  final String referenceName, script;
  final int requestedSceneCount, sceneTransition;
  final bool technicalStyle;
  final List<ReferenceBoard> boards;
  ReferenceDocument copyWith({
    String? reference,
    ReferenceAnimationCheckpoint? animationPreparation,
    DesignProfile? profile,
    bool clearProfile = false,
    String? referenceName,
    String? script,
    int? requestedSceneCount,
    int? sceneTransition,
    List<ReferenceBoard>? boards,
    bool? technicalStyle,
  }) => ReferenceDocument(
    reference: reference ?? this.reference,
    animationPreparation: animationPreparation ?? this.animationPreparation,
    profile: clearProfile ? null : profile ?? this.profile,
    referenceName: referenceName ?? this.referenceName,
    script: script ?? this.script,
    requestedSceneCount: requestedSceneCount ?? this.requestedSceneCount,
    sceneTransition: sceneTransition ?? this.sceneTransition,
    boards: boards ?? this.boards,
    technicalStyle: technicalStyle ?? this.technicalStyle,
  );
  Map<String, dynamic> toJson() => {
    'version': 1,
    if (animationPreparation != null)
      'animationPreparation': animationPreparation!.toJson(),
    'reference': reference,
    'referenceName': referenceName,
    if (profile != null) 'designProfile': profile!.toJson(),
    'script': script,
    if (requestedSceneCount != 0) 'requestedSceneCount': requestedSceneCount,
    if (sceneTransition != 0) 'sceneTransition': sceneTransition,
    'boards': boards.map((b) => b.toJson()).toList(),
    if (technicalStyle) 'technicalStyle': true,
  };
  factory ReferenceDocument.fromJson(Map<String, dynamic> j) {
    if (j['version'] != 1) {
      throw const FormatException('Unsupported visual draft');
    }
    return ReferenceDocument(
      reference: j['reference'] as String?,
      animationPreparation: j['animationPreparation'] == null
          ? null
          : ReferenceAnimationCheckpoint.fromJson(
              Map<String, dynamic>.from(j['animationPreparation'] as Map),
            ),
      profile: j['designProfile'] == null
          ? null
          : DesignProfile.fromJson(j['designProfile']),
      referenceName: j['referenceName'] as String? ?? '',
      script: j['script'] as String? ?? '',
      requestedSceneCount: _boundedInt(j['requestedSceneCount'], 6),
      sceneTransition: _boundedInt(j['sceneTransition'], 3),
      technicalStyle: j['technicalStyle'] == true,
      boards: (j['boards'] as List)
          .map((b) => ReferenceBoard.fromJson(Map<String, dynamic>.from(b)))
          .toList(),
    );
  }
  static int _boundedInt(Object? value, int max) =>
      value is int && value >= 0 && value <= max ? value : 0;
  String encode() => jsonEncode(toJson());
}

abstract interface class ReferenceRepository {
  Future<ReferenceDocument?> read(String id);
  Future<void> write(String id, ReferenceDocument doc);
}
