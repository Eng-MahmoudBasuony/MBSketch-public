part of 'reference_production.dart';

/// Work on an isolated board. Only the caller owns the production lock.
Future<({ReferenceBoard board, Scene scene})> _reviseReferenceRegions({
  required StudioAi planner,
  required ReferenceImageAi images,
  required ReferenceVectorizer vectorizer,
  required ReferenceBoard board,
  required List<String> issues,
  required String model,
  required Uint8List reference,
  required Size canvas,
  required bool Function() active,
  required Future<void> Function(ReferenceBoard) onPrepared,
}) async {
  final session = ReferenceCubit(
    projectId: newId(),
    repository: _ProductionDraft(
      ReferenceDocument(
        reference: base64Encode(reference),
        script: board.sourceScript ?? board.narration ?? '',
        boards: [board],
        profile: board.profile,
      ),
    ),
    planner: planner,
    images: images,
    vectorizer: vectorizer,
    model: model,
    ownsImages: false,
    isOperationCurrent: () => active(),
    canvas: canvas,
  );
  void check() {
    if (!active()) {
      throw const FormatException('stale_project');
    }
    if (session.state.generationFailure != null) {
      throw session.state.generationFailure!;
    }
    if (session.state.message.isNotEmpty) {
      throw FormatException(session.state.message);
    }
  }

  try {
    check();
    await session.load();
    await session.reviseRegions(board.id, issues);
    check();
    String geometry(ReferenceBoard value) {
      final regions = [
        for (final part in value.parts)
          jsonEncode({
            'crop': [
              part.crop.left,
              part.crop.top,
              part.crop.width,
              part.crop.height,
            ],
            'contours': [
              for (final loop in part.contours)
                [
                  for (final point in loop) [point.dx, point.dy],
                ],
            ],
          }),
      ]..sort();
      return jsonEncode(regions);
    }

    if (geometry(session.state.document.boards.single) == geometry(board)) {
      throw const FormatException('Region revision did not change geometry');
    }
    await onPrepared(session.state.document.boards.single);
    check();
    final scenes = await session.prepareScenes(
      canvas,
      separateElements: true,
      onPreparedBoard: onPrepared,
    );
    check();
    if (scenes == null || scenes.length != 1) {
      throw const FormatException('Invalid region-only revision');
    }
    final result = session.state.document.boards.single;
    if (result.image != board.image ||
        result.id != board.id ||
        result.narration != board.narration ||
        result.title != board.title ||
        result.prompt != board.prompt ||
        result.sourceScript != board.sourceScript) {
      throw const FormatException('Region revision changed source identity');
    }
    return (board: result, scene: scenes.single);
  } finally {
    await session.close();
  }
}
