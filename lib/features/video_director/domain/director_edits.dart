import 'dart:convert';

import '../../../core/document/domain/project.dart';
import '../../layers/domain/layer_operations.dart';
import '../../scene_sync/domain/sync_document.dart';
import '../../script_studio/domain/studio_document.dart';

/// Pure command validation. Patches retain IDs and unknown fields; scene order
/// has one source of truth and never acquires a parallel persisted ordering.
DoodleProject editDirectorScene(
  DoodleProject project,
  Map<String, dynamic> args,
) {
  final id = checkedText(args['sceneId'], 100);
  final index = project.scenes.indexWhere((s) => s.id == id);
  if (index < 0) throw const FormatException('Unknown scene');
  final scene = project.scenes[index];
  var graphics = scene.graphics;
  final edits = checkedList(args['edits'] ?? [], directorEditLimit);
  for (final raw in edits) {
    final edit = object(raw);
    final graphicId = checkedText(edit['graphicId'], 100);
    final at = graphics.indexWhere((g) => g.id == graphicId);
    if (at < 0) throw const FormatException('Unknown element');
    final g = graphics[at];
    if (g.locked || !g.visible) {
      throw const FormatException('Protected element');
    }
    final property = checkedText(edit['property'], 30);
    if (g.groupId != null && const ['x', 'y', 'rotation'].contains(property)) {
      throw const FormatException('Use group editing');
    }
    Graphic next;
    if (property == 'text') {
      if (g.text == null || g.formatRuns.isNotEmpty) {
        throw const FormatException('Protected text formatting');
      }
      next = g.copyWith(text: checkedText(edit['value'], 2000));
    } else if (property == 'fontSize') {
      if (g.text == null) throw const FormatException('Not text');
      next = g.copyWith(fontSize: checkedNumber(edit['value'], 1, 1000));
    } else if (const ['color', 'bold', 'italic'].contains(property)) {
      if (g.formatRuns.isNotEmpty) {
        throw const FormatException('Protected text formatting');
      }
      if (property == 'color') {
        final value = checkedText(edit['value'], 7);
        if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
          throw const FormatException('Invalid color');
        }
        final color = 0xff000000 | int.parse(value.substring(1), radix: 16);
        final connector = g.sourceJson['FlutterConnection'];
        if (connector is Map) {
          next = g.copyWith(
            sourceJson: freezeSource({
              ...g.sourceJson,
              'FlutterConnection': {...connector, 'stroke': value},
            }),
          );
        } else {
          if (g.text == null) {
            throw const FormatException('Use artwork revision');
          }
          next = g.copyWith(color: color);
        }
      } else {
        if (g.text == null || edit['value'] is! bool) {
          throw const FormatException('Invalid text style');
        }
        next = property == 'bold'
            ? g.copyWith(bold: edit['value'] as bool)
            : g.copyWith(italic: edit['value'] as bool);
      }
    } else {
      final p = LayerProperty.values
          .where((p) => p.name == property)
          .firstOrNull;
      if (p == null) throw const FormatException('Unsupported property');
      if (const [LayerProperty.delay, LayerProperty.duration].contains(p) &&
          g.sourceJson[graphicSyncKey] is Map) {
        throw const FormatException('Protected synchronized timing');
      }
      final value = checkedNumber(
        edit['value'],
        -directorCoordinateLimit,
        directorCoordinateLimit,
      );
      if ((p == LayerProperty.delay || p == LayerProperty.duration) &&
          (value < 0 || value > LayerOperations.timingLimit)) {
        throw const FormatException('Invalid timing');
      }
      if ((p == LayerProperty.width || p == LayerProperty.height) &&
          value < 1) {
        throw const FormatException('Invalid geometry');
      }
      next = LayerOperations.patch(g, p, value);
    }
    if (jsonEncode(next.toJson()) != jsonEncode(g.toJson())) {
      graphics = [...graphics]..[at] = next;
    }
  }
  if (args['move'] != null) {
    final move = object(args['move']);
    final ids = checkedList(
      move['ids'],
      directorEditLimit,
    ).map((v) => checkedText(v, 100)).toSet();
    // This is the established layer-list policy, including hidden and locked
    // rows. Geometry restrictions are independent of explicit order moves.
    final placement = LayerPlacement.values
        .where((p) => p.name == move['placement'])
        .firstOrNull;
    if (placement == null ||
        (move['position'] != null && move['position'] is! int)) {
      throw const FormatException('Invalid order');
    }
    final order = LayerOperations.move(
      graphics,
      ids,
      placement,
      reference: move['reference'] as String?,
      position: move['position'] as int?,
    );
    if (order == null) throw const FormatException('Invalid order');
    final byId = {for (final g in graphics) g.id: g};
    if (byId.length != graphics.length) {
      throw const FormatException('Duplicate elements');
    }
    graphics = [for (final id in order) byId[id]!];
  }
  var cameras = scene.cameras;
  if (args['camera'] != null) {
    final c = object(args['camera']);
    final start = checkedNumber(c['start'], 0, LayerOperations.timingLimit);
    final end = checkedNumber(c['end'], 0, LayerOperations.timingLimit);
    final ease = CameraEase.values
        .where((e) => e.name == c['ease'])
        .firstOrNull;
    if (end <= start || ease == null) {
      throw const FormatException('Invalid camera');
    }
    cameras = [
      ...cameras,
      CameraMove(
        start: start,
        end: end,
        fromX: checkedNumber(c['fromX'], 0, project.settings.size.width),
        fromY: checkedNumber(c['fromY'], 0, project.settings.size.height),
        toX: checkedNumber(c['toX'], 0, project.settings.size.width),
        toY: checkedNumber(c['toY'], 0, project.settings.size.height),
        fromZoom: checkedNumber(c['fromZoom'], 1, directorCameraZoomLimit),
        toZoom: checkedNumber(c['toZoom'], 1, directorCameraZoomLimit),
        ease: ease,
      ),
    ];
  }
  final next = scene.copyWith(
    graphics: graphics,
    cameras: cameras,
    name: args['name'] == null ? null : checkedText(args['name'], 150),
    holdDuration: args['hold'] == null
        ? null
        : checkedNumber(args['hold'], 0, LayerOperations.timingLimit),
  );
  if (jsonEncode(scene.toJson()) == jsonEncode(next.toJson())) return project;
  return project.copyWith(scenes: [...project.scenes]..[index] = next);
}

const directorEditLimit = 600;
const directorCoordinateLimit = 100000.0;
const directorCameraZoomLimit = 8.0;

DoodleProject reorderDirectorScenes(
  DoodleProject project,
  Map<String, dynamic> args,
) {
  final order = checkedList(
    args['ids'],
    directorEditLimit,
  ).map((v) => checkedText(v, 100)).toList();
  final byId = {for (final s in project.scenes) s.id: s};
  if (order.length != project.scenes.length ||
      byId.length != order.length ||
      order.toSet().length != order.length ||
      !order.every(byId.containsKey)) {
    throw const FormatException('Invalid scene order');
  }
  if (project.scenes.indexed.every((s) => s.$2.id == order[s.$1])) {
    return project;
  }
  return project.copyWith(scenes: [for (final id in order) byId[id]!]);
}
