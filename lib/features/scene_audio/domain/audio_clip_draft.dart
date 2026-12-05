import '../../../core/document/domain/project.dart';

enum AudioClipEditAction { apply, remove }

/// A temporary edit of embedded audio; it never changes the live project.
class AudioClipDraft {
  AudioClipDraft.fromClip(this.original)
    : start = original.trimStart,
      end = original.trimEnd,
      volume = original.volume,
      drawingOnly = original.drawingOnly;
  const AudioClipDraft._({
    required this.original,
    required this.start,
    required this.end,
    required this.volume,
    required this.drawingOnly,
  });
  final AudioClip original;
  final double start, end, volume;
  final bool drawingOnly;
  bool get canApply => start >= 0 && (end == 0 || end > start);
  AudioClipDraft copyWith({
    double? start,
    double? end,
    double? volume,
    bool? drawingOnly,
  }) => AudioClipDraft._(
    original: original,
    start: start ?? this.start,
    end: end ?? this.end,
    volume: volume ?? this.volume,
    drawingOnly: drawingOnly ?? this.drawingOnly,
  );

  AudioClip toClip() {
    if (!canApply) {
      throw const FormatException('Audio trim end must follow its start.');
    }
    if (start == original.trimStart &&
        end == original.trimEnd &&
        volume == original.volume &&
        drawingOnly == original.drawingOnly) {
      return original;
    }
    return AudioClip(
      name: original.name,
      data: original.data,
      beforeLeveling: original.beforeLeveling,
      trimStart: start,
      trimEnd: end,
      volume: volume,
      drawingOnly: drawingOnly,
    );
  }
}

class AudioClipEdit {
  const AudioClipEdit(this.action, this.draft);
  final AudioClipEditAction action;
  final AudioClipDraft draft;
  String get legacyResult => action.name;
  AudioClip? get clip =>
      action == AudioClipEditAction.remove ? null : draft.toClip();
}
