part of 'reference_cubit.dart';

/// Holds the undo boundary for the prompt, not the editor's document history.
/// All normal requests, cancellation and draft resets share one write queue.
final class _ReferenceDraftSession {
  _ReferenceDraftSession({
    required this.read,
    required this.publish,
    required this.operations,
    required this.writer,
    required this.generation,
    required this.images,
    required this.planner,
    required this.vectorizer,
  });

  final ReferenceState Function() read;
  final void Function(ReferenceState) publish;
  final ReferenceOperationController operations;
  final ReferenceDraftWriter writer;
  final ReferenceGenerationSessions generation;
  final ReferenceImageAi images;
  final StudioAi planner;
  final ReferenceVectorizer? vectorizer;

  ReferenceState get state => read();
  bool get _obsolete => operations.obsolete;
  ReferenceDocument? _clearedDraft;
  bool get canUndoClear => _clearedDraft != null && !state.busy;

  Future<void> load({
    required Future<ReferenceDocument?> Function() readDocument,
    required String? initialReference,
    required DesignProfile? initialProfile,
    required bool initialTechnicalStyle,
  }) => run(() async {
    final doc =
        await readDocument() ??
        ReferenceDocument(
          reference:
              initialReference ??
              (initialProfile?.references.isNotEmpty == true
                  ? base64Encode(initialProfile!.references.first.png)
                  : null),
          profile: initialProfile,
          technicalStyle: initialTechnicalStyle && initialProfile == null,
        );
    if (!_obsolete) {
      publish(
        ReferenceState(
          generationSessions: state.generationSessions,
          document: doc,
          loaded: true,
          busy: true,
        ),
      );
      await _loadCheckpoints(doc);
    }
  });

  Future<void> edit(ReferenceDocument Function(ReferenceDocument) change) =>
      run(() => save(change(state.document)));

  Future<bool> clearDraft() async {
    if (!state.loaded || operations.blocked || _obsolete) return false;
    final before = state.document;
    var committed = false;
    await operations.reset(() async {
      generation.clear();
      publish(state._working());
      try {
        await Future.wait([images.cancel(), planner.cancel()]);
        if (_obsolete) return;
        await save(before.clearUnapproved());
        if (_obsolete) return;
        _clearedDraft = before;
        committed = true;
      } catch (_) {
        if (!_obsolete) {
          publish(
            state._finished(
              'Could not clear the draft. Saved artwork is unchanged.',
            ),
          );
        }
      } finally {
        if (!operations.closing && state.busy) {
          publish(
            state._finished(
              committed
                  ? 'Prompt cleared. Visual reference and approved artwork are kept.'
                  : '',
            ),
          );
        }
      }
    });
    return committed;
  }

  Future<bool> undoClear() async {
    final previous = _clearedDraft;
    if (previous == null || state.busy) return false;
    var restored = false;
    await run(() async {
      try {
        await save(previous);
        restored = !_obsolete;
      } catch (_) {
        if (!_obsolete) _clearedDraft = previous;
        rethrow;
      }
    });
    return restored;
  }

  Future<void> run(
    Future<void> Function() work, {
    String busyMessage = '',
  }) async {
    if (state.busy || operations.blocked) return;
    _clearedDraft = null;
    publish(state._working(busyMessage));
    await operations.run(
      work,
      onComplete: () => publish(state._finished()),
      onFailure: (error) => publish(state._failed(error)),
    );
  }

  Future<void> save(ReferenceDocument doc) => writer.save(
    doc,
    active: () => !_obsolete,
    onSaved: (saved) => publish(state._saved(saved)),
  );

  Future<void> _loadCheckpoints(
    ReferenceDocument doc, {
    bool busy = true,
    String message = '',
  }) async {
    final epoch = operations.epoch;
    bool isCurrent() => !_obsolete && epoch == operations.epoch;
    final infos = await generation.load(doc, isCurrent: isCurrent);
    if (infos == null || !isCurrent()) return;
    publish(
      ReferenceState(
        generationSessions: infos,
        message: message,
        document: doc,
        loaded: true,
        busy: busy,
      ),
    );
  }

  Future<void> cancel(String message) async {
    if (!state.busy) return;
    await operations.reset(() async {
      generation.clear();
      try {
        await Future.wait([
          images.cancel(),
          planner.cancel(),
          if (vectorizer case CancellableReferenceVectorizer native)
            native.cancel(),
        ]);
        await writer.drained;
      } finally {
        if (!_obsolete) {
          await _loadCheckpoints(state.document, busy: false, message: message);
        }
        if (!operations.closing && state.busy) publish(state._finished());
      }
    });
  }
}
