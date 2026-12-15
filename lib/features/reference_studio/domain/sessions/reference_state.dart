part of 'reference_cubit.dart';

class ReferenceState {
  ReferenceState({
    ReferenceDocument? document,
    this.busy = false,
    this.loaded = false,
    this.message = '',
    this.details = '',
    this.preparation,
    this.generationFailure,
    Map<String, ProfileGenerationSessionInfo> generationSessions = const {},
  }) : generationSessions = Map.unmodifiable(generationSessions),
       document = document ?? ReferenceDocument();
  final ReferenceDocument document;
  final bool busy, loaded;
  final ReferencePreparationProgress? preparation;
  final String message;
  final String? details;
  final ProfileGenerationFailure? generationFailure;
  final Map<String, ProfileGenerationSessionInfo> generationSessions;
  ProfileGenerationSessionInfo? boardGeneration(String id) =>
      generationSessions[referenceBoardGenerationSubject(id)];
  bool hasPendingBoardGeneration(String id) {
    final info = boardGeneration(id);
    if (info == null) return false;
    final board = document.boards.firstWhere((b) => b.id == id);
    final delivered = board.candidate ?? (board.approved ? board.image : null);
    return !_delivered(info, delivered);
  }

  bool canResumeBoardGeneration(String id) {
    final info = boardGeneration(id);
    if (info == null || !_canResume(info)) return false;
    final b = document.boards.firstWhere((b) => b.id == id);
    return info.sourceKey == referenceGenerationSourceKey(document, b);
  }

  ProfileGenerationSessionInfo? partGeneration(String board, String part) =>
      generationSessions[referencePartGenerationSubject(board, part)];
  bool hasPendingPartGeneration(String board, String part) {
    final info = partGeneration(board, part);
    if (info == null) return false;
    final p = document.boards
        .firstWhere((b) => b.id == board)
        .parts
        .firstWhere((p) => p.id == part);
    final image = p.candidate ?? p.image;
    return !_delivered(info, image);
  }

  bool _delivered(ProfileGenerationSessionInfo info, String? image) =>
      info.stage == ProfileGenerationStage.ready &&
      image != null &&
      info.candidateHash == profileGenerationDigest(base64Decode(image));

  bool _canResume(ProfileGenerationSessionInfo info) => !const {
    ProfileFailureKind.corruptSession,
    ProfileFailureKind.quality,
    ProfileFailureKind.budget,
  }.contains(info.failure?.kind);
  bool canResumePartGeneration(String board, String part) {
    final info = partGeneration(board, part);
    if (info == null || !_canResume(info)) return false;
    final b = document.boards.firstWhere((b) => b.id == board),
        p = b.parts.firstWhere((p) => p.id == part);
    return info.sourceKey == referenceGenerationSourceKey(document, b, part: p);
  }

  ReferenceState _working([String message = '']) => ReferenceState(
    document: document,
    generationSessions: generationSessions,
    busy: true,
    loaded: loaded,
    message: message,
  );

  ReferenceState _finished([String message = '']) => ReferenceState(
    document: document,
    generationSessions: generationSessions,
    loaded: true,
    message: message,
  );

  ReferenceState _failed(Object error) => ReferenceState(
    document: document,
    generationSessions: generationSessions,
    loaded: loaded,
    generationFailure: error is ProfileGenerationFailure ? error : null,
    details: error is ProfileVisualReviewStopped ? error.review.correction : '',
    message: _referenceFailureMessage(error),
  );

  ReferenceState _saved(ReferenceDocument saved) {
    final subjects = {
      for (final board in saved.boards) ...[
        referenceBoardGenerationSubject(board.id),
        for (final part in board.parts)
          referencePartGenerationSubject(board.id, part.id),
      ],
    };
    return ReferenceState(
      document: saved,
      busy: true,
      loaded: true,
      preparation: preparation,
      generationSessions: {
        for (final key in subjects) key: ?generationSessions[key],
      },
    );
  }

  ReferenceState _refreshed(
    String subject,
    ProfileGenerationSessionInfo info,
  ) => ReferenceState(
    generationSessions: {...generationSessions, subject: info},
    document: document,
    loaded: loaded,
    busy: busy,
    message: message,
  );
  ReferenceState _generationFailed(ProfileGenerationFailure error) =>
      ReferenceState(
        generationSessions: generationSessions,
        document: document,
        loaded: loaded,
        busy: busy,
        generationFailure: error,
        message: error.message,
      );
  ReferenceState _preparing(
    ReferencePreparationProgress progress,
    String message,
  ) => ReferenceState(
    generationSessions: generationSessions,
    document: document,
    loaded: true,
    busy: true,
    preparation: progress,
    message: message,
  );
}
