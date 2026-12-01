import 'dart:ui';

import '../../../core/document/domain/project.dart';
import 'focus_targets.dart';
import '../../../core/rendering/timeline.dart';

/// Focus is compiled into ordinary camera moves. Existing renderers and saved
/// camera timing remain the sole source of playback/export truth.
class FocusEffect {
  const FocusEffect({
    required this.id,
    required String targetId,
    required this.start,
    this.transition = FocusLimits.transition,
    this.hold = FocusLimits.hold,
    this.returnToStart = true,
    this.padding = FocusLimits.padding,
    this.returnDuration,
    this.enabled = true,
    this.framing,
  }) : _singleTarget = targetId,
       _targets = null;

  FocusEffect.selection({
    required this.id,
    required List<String> targetIds,
    required this.start,
    this.transition = FocusLimits.transition,
    this.hold = FocusLimits.hold,
    this.returnToStart = true,
    this.padding = FocusLimits.padding,
    this.returnDuration,
    this.enabled = true,
    this.framing,
  }) : _singleTarget = null,
       _targets = List.unmodifiable(targetIds.toSet());
  static const key = 'FlutterElementFocus';
  final String id;
  final String? _singleTarget;
  final List<String>? _targets;
  List<String> get targetIds => _targets ?? List.unmodifiable([_singleTarget!]);
  String get targetId => targetIds.firstOrNull ?? '';
  final FocusFraming? framing;
  final double start, transition, hold;
  final bool returnToStart, enabled;
  final double padding;
  final double? returnDuration;
  double get returnTransition => returnDuration ?? transition;
  static const _unchanged = Object();
  FocusEffect copyWith({
    double? start,
    double? transition,
    double? hold,
    bool? returnToStart,
    double? padding,
    Object? returnDuration = _unchanged,
    bool? enabled,
    Object? framing = _unchanged,
    List<String>? targetIds,
  }) => FocusEffect.selection(
    id: id,
    targetIds: targetIds ?? this.targetIds,
    start: start ?? this.start,
    transition: transition ?? this.transition,
    hold: hold ?? this.hold,
    returnToStart: returnToStart ?? this.returnToStart,
    padding: padding ?? this.padding,
    returnDuration: identical(returnDuration, _unchanged)
        ? this.returnDuration
        : returnDuration as double?,
    enabled: enabled ?? this.enabled,
    framing: identical(framing, _unchanged)
        ? this.framing
        : framing as FocusFraming?,
  );
  bool sameSettings(FocusEffect other) =>
      id == other.id &&
      targetIds.length == other.targetIds.length &&
      targetIds.every(other.targetIds.contains) &&
      (framing == null
          ? other.framing == null
          : framing!.sameAs(other.framing)) &&
      start == other.start &&
      transition == other.transition &&
      hold == other.hold &&
      returnToStart == other.returnToStart &&
      padding == other.padding &&
      returnTransition == other.returnTransition;
  double get end =>
      start + transition + hold + (returnToStart ? returnTransition : 0);
  Map<String, Object> toJson() => {
    'version': 2,
    'id': id,
    'targetIds': targetIds,
    if (framing != null) 'framing': framing!.toJson(),
    'start': start,
    'transition': transition,
    'hold': hold,
    'return': returnToStart,
    'padding': padding,
    'returnDuration': returnTransition,
    'enabled': enabled,
  };
  static FocusEffect? of(CameraMove move) {
    final data = move.sourceJson[key];
    if (data is! Map ||
        (data['version'] != 1 && data['version'] != 2) ||
        data['id'] is! String ||
        (data['version'] == 1
            ? data['targetId'] is! String
            : data['targetIds'] is! List ||
                  !(data['targetIds'] as List).every((v) => v is String)) ||
        data['return'] is! bool) {
      return null;
    }
    bool valid(Object? v, double min, double max) =>
        v is num && v.isFinite && v >= min && v <= max;
    if (!valid(data['start'], 0, FocusLimits.maxStart) ||
        !valid(
          data['transition'],
          FocusLimits.minTransition,
          FocusLimits.maxTransition,
        ) ||
        !valid(data['hold'], 0, FocusLimits.maxHold) ||
        (data['padding'] != null &&
            !valid(data['padding'], 0, FocusLimits.maxPadding)) ||
        (data['returnDuration'] != null &&
            !valid(
              data['returnDuration'],
              FocusLimits.minTransition,
              FocusLimits.maxTransition,
            ))) {
      return null;
    }
    final padding =
        (data['padding'] as num?)?.toDouble() ?? FocusLimits.padding;
    final frame = data['version'] == 2
        ? FocusFraming.fromJson(data['framing'])
        : null;
    if (data['framing'] != null && frame == null) return null;
    final returning = move.sourceJson['FlutterFocusRole'] == 'return';
    return FocusEffect.selection(
      id: data['id'],
      targetIds: data['version'] == 1
          ? [data['targetId'] as String]
          : List<String>.from(data['targetIds']),
      framing:
          frame ??
          FocusFraming(
            returning
                ? Offset(move.fromX, move.fromY)
                : Offset(move.toX, move.toY),
            returning ? move.fromZoom : move.toZoom,
            padding,
          ),
      start: (data['start'] as num).toDouble(),
      transition: (data['transition'] as num).toDouble(),
      hold: (data['hold'] as num).toDouble(),
      returnToStart: data['return'],
      padding: (data['padding'] as num?)?.toDouble() ?? FocusLimits.padding,
      returnDuration: (data['returnDuration'] as num?)?.toDouble(),
      enabled: move.enabled,
    );
  }

  static bool isFirst(CameraMove move) =>
      FocusEffect.of(move) != null &&
      move.sourceJson['FlutterFocusRole'] == 'entry';
  static List<CameraMove> remove(Scene scene, String id) =>
      scene.cameras.where((c) => of(c)?.id != id).toList();
  static List<CameraMove> setEnabled(Scene scene, String id, bool enabled) {
    final effect = scene.cameras
        .map(of)
        .whereType<FocusEffect>()
        .where((f) => f.id == id)
        .firstOrNull;
    if (effect == null) return scene.cameras;
    if (enabled &&
        conflicts(
          scene,
          effect.start,
          effect.end,
          excluding: id,
          persists: !effect.returnToStart,
        )) {
      throw const FormatException(
        'Focus overlaps an existing camera effect. Choose another time.',
      );
    }
    return scene.cameras
        .map(
          (c) => of(c)?.id == id
              ? CameraMove.fromJson({
                  ...c.toJson(),
                  'FlutterFocusDisabled': !enabled,
                  key: {...effect.toJson(), 'enabled': enabled},
                })
              : c,
        )
        .toList();
  }

  static List<CameraMove> remapTargets(
    List<CameraMove> cameras,
    Map<String, String> targets,
  ) {
    if (!cameras.any((c) => of(c) != null)) return cameras;
    final groups = <String, String>{};
    return cameras.map((camera) {
      final focus = of(camera);
      if (focus == null) return camera;
      final group = groups.putIfAbsent(focus.id, newId);
      return CameraMove.fromJson({
        ...camera.toJson(),
        'FlutterId': newId(),
        key: {
          ...focus.toJson(),
          'id': group,
          'targetIds': [for (final id in focus.targetIds) targets[id] ?? id],
        },
      });
    }).toList();
  }

  static bool conflicts(
    Scene scene,
    double start,
    double end, {
    String? excluding,
    bool persists = false,
  }) => scene.cameras.any((c) {
    if (!c.enabled) return false;
    final focus = of(c);
    if (focus?.id == excluding && excluding != null) return false;
    final cEnd = focus != null && !focus.returnToStart
        ? double.infinity
        : c.end;
    return c.start < (persists ? double.infinity : end) && cEnd > start;
  });

  List<CameraMove> compile(Scene scene, ProjectSettings settings) {
    if (!padding.isFinite ||
        padding < 0 ||
        padding > FocusLimits.maxPadding ||
        !returnTransition.isFinite ||
        returnTransition < FocusLimits.minTransition ||
        returnTransition > FocusLimits.maxTransition ||
        !start.isFinite ||
        start < 0 ||
        start > FocusLimits.maxStart ||
        !transition.isFinite ||
        transition < FocusLimits.minTransition ||
        transition > FocusLimits.maxTransition ||
        !hold.isFinite ||
        hold < 0 ||
        hold > FocusLimits.maxHold) {
      throw const FormatException('Invalid focus timing.');
    }
    final captured =
        (framing ??
                FocusFraming.capture(
                  FocusTargets(scene, targetIds).bounds,
                  settings.size,
                  padding,
                ))
            .withPadding(padding, settings.size);
    final size = settings.size;
    if (![
          captured.center.dx,
          captured.center.dy,
          captured.zoom,
        ].every((v) => v.isFinite) ||
        captured.zoom < FocusLimits.minZoom) {
      throw const FormatException('This selection has no valid focus bounds.');
    }
    if (enabled &&
        conflicts(scene, start, end, excluding: id, persists: !returnToStart)) {
      throw const FormatException(
        'Focus overlaps an existing camera effect. Choose another time.',
      );
    }
    final original = CameraTimeline(remove(scene, id)).resolve(size, start);
    if (!original.scale.isFinite ||
        original.scale <= 0 ||
        !original.translate.dx.isFinite ||
        !original.translate.dy.isFinite) {
      throw const FormatException('The camera has an invalid start state.');
    }
    final reference =
        (size.center(Offset.zero) - original.translate) / original.scale;
    final center = captured.center;
    final zoom = captured.zoom;
    final metadata = copyWith(framing: captured).toJson();
    CameraMove move(
      String role,
      double a,
      double b,
      Offset from,
      double fromZoom,
      Offset to,
      double toZoom,
    ) => CameraMove(
      sourceJson: freezeSource({
        key: metadata,
        'FlutterFocusRole': role,
        if (!enabled) 'FlutterFocusDisabled': true,
      }),
      start: a,
      end: b,
      fromX: from.dx,
      fromY: from.dy,
      fromZoom: fromZoom,
      toX: to.dx,
      toY: to.dy,
      toZoom: toZoom,
      ease: CameraEase.easeInOut,
    );
    return [
      move(
        'entry',
        start,
        start + transition,
        reference,
        original.scale,
        center,
        zoom,
      ),
      if (hold > 0)
        move(
          'hold',
          start + transition,
          start + transition + hold,
          center,
          zoom,
          center,
          zoom,
        ),
      if (returnToStart)
        move(
          'return',
          start + transition + hold,
          end,
          center,
          zoom,
          reference,
          original.scale,
        ),
    ];
  }
}
