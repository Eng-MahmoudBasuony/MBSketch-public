import 'project.dart';

const elementExitKey = 'FlutterElementExit';

enum ExitMotion { fade, shrink, slide }

enum ExitDirection { left, right, up, down }

/// Optional playback behavior. Missing data preserves settled legacy artwork.
class ElementExitSettings {
  const ElementExitSettings({
    this.hold = defaultHold,
    this.duration = defaultDuration,
    this.motion = ExitMotion.fade,
    this.direction = ExitDirection.right,
  });
  static const defaultHold = 3.0;
  static const defaultDuration = .35;
  static const maxHold = 3600.0;
  static const maxDuration = 10.0;
  final double hold, duration;
  final ExitMotion motion;
  final ExitDirection direction;
  static bool validHoldText(String? text) => _validText(text, maxHold);
  static bool validDurationText(String? text) => _validText(text, maxDuration);
  static bool _validText(String? text, double max) {
    final value = double.tryParse(text ?? '');
    return value != null && value.isFinite && value >= 0 && value <= max;
  }

  bool get isValid =>
      hold.isFinite &&
      hold >= 0 &&
      hold <= maxHold &&
      duration.isFinite &&
      duration >= 0 &&
      duration <= maxDuration;

  static ElementExitSettings? of(Graphic graphic) {
    final data = graphic.sourceJson[elementExitKey];
    if (data is! Map || data['enabled'] != true) return null;
    final motion = ExitMotion.values
        .where((v) => v.name == data['motion'])
        .firstOrNull;
    final direction = ExitDirection.values
        .where((v) => v.name == data['direction'])
        .firstOrNull;
    if (motion == null ||
        direction == null ||
        data['hold'] is! num ||
        data['duration'] is! num) {
      return null;
    }
    final result = ElementExitSettings(
      hold: (data['hold'] as num).toDouble(),
      duration: (data['duration'] as num).toDouble(),
      motion: motion,
      direction: direction,
    );
    return result.isValid ? result : null;
  }

  Map<String, dynamic> toJson() => {
    'enabled': true,
    'hold': hold,
    'duration': duration,
    'motion': motion.name,
    'direction': direction.name,
  };
  static Graphic apply(Graphic graphic, ElementExitSettings? value) {
    if (value != null && !value.isValid) return graphic;
    if (of(graphic) == value &&
        (value != null || !graphic.sourceJson.containsKey(elementExitKey))) {
      return graphic;
    }
    final data = {...graphic.sourceJson}..remove(elementExitKey);
    if (value != null) data[elementExitKey] = value.toJson();
    return graphic.copyWith(sourceJson: freezeSource(data));
  }

  @override
  bool operator ==(Object other) =>
      other is ElementExitSettings &&
      hold == other.hold &&
      duration == other.duration &&
      motion == other.motion &&
      direction == other.direction;
  @override
  int get hashCode => Object.hash(hold, duration, motion, direction);
}
