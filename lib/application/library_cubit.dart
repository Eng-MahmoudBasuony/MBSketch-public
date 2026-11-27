import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/library_repository.dart';
import '../domain/project.dart';

class LibraryState {
  LibraryState({
    Iterable<Graphic> graphics = const [],
    Iterable<Scene> templates = const [],
    this.busy = false,
    this.graphicsTotal = 0,
    this.graphicsQuery = '',
  }) : graphics = List.unmodifiable(graphics),
       templates = List.unmodifiable(templates);
  final List<Graphic> graphics;
  final List<Scene> templates;
  final bool busy;
  final int graphicsTotal;
  final String graphicsQuery;
  bool get hasMoreGraphics => graphics.length < graphicsTotal;
  LibraryState copyWith({
    Iterable<Graphic>? graphics,
    Iterable<Scene>? templates,
    bool? busy,
    int? graphicsTotal,
    String? graphicsQuery,
  }) => LibraryState(
    graphics: graphics ?? this.graphics,
    templates: templates ?? this.templates,
    busy: busy ?? this.busy,
    graphicsTotal: graphicsTotal ?? this.graphicsTotal,
    graphicsQuery: graphicsQuery ?? this.graphicsQuery,
  );
}

class LibraryCleanupResult {
  LibraryCleanupResult(Iterable<Graphic> removed)
    : removed = List.unmodifiable(removed);

  final List<Graphic> removed;
}

/// Serial persistence prevents rapid library edits from overwriting each other.
/// State is committed only after durable storage succeeds.
class LibraryCubit extends Cubit<LibraryState> {
  LibraryCubit(this.repository) : super(LibraryState());
  final LibraryRepository repository;
  bool get supportsPaging => repository is PagedLibraryRepository;
  Future<void> _pending = Future.value();
  Future<void> _enqueue(Future<void> Function() change) {
    final result = _pending.then((_) async {
      if (isClosed) return;
      emit(state.copyWith(busy: true));
      try {
        await change();
      } finally {
        if (!isClosed) emit(state.copyWith(busy: false));
      }
    });
    _pending = result.catchError((Object _) {});
    return result;
  }

  Future<void> load() => _enqueue(() async {
    final page = repository is PagedLibraryRepository
        ? await (repository as PagedLibraryRepository).libraryPage(
            offset: 0,
            limit: 20,
          )
        : null;
    final graphics = page?.graphics ?? await repository.library();
    final templates = await repository.templates();
    if (!isClosed) {
      emit(
        state.copyWith(
          graphics: graphics,
          graphicsTotal: page?.total ?? graphics.length,
          graphicsQuery: '',
          templates: templates,
        ),
      );
    }
  });
  Future<void> searchGraphics(String query) => _enqueue(() async {
    final normalized = query.trim().toLowerCase();
    if (normalized == state.graphicsQuery) return;
    if (repository is! PagedLibraryRepository) {
      return;
    }
    final page = await (repository as PagedLibraryRepository).libraryPage(
      offset: 0,
      limit: 20,
      query: normalized,
    );
    if (!isClosed) {
      emit(
        state.copyWith(
          graphics: page.graphics,
          graphicsTotal: page.total,
          graphicsQuery: normalized,
        ),
      );
    }
  });

  Future<void> loadMoreGraphics() => _enqueue(() async {
    if (!state.hasMoreGraphics || repository is! PagedLibraryRepository) return;
    final page = await (repository as PagedLibraryRepository).libraryPage(
      offset: state.graphics.length,
      limit: 20,
      query: state.graphicsQuery,
    );
    if (!isClosed) {
      emit(
        state.copyWith(
          graphics: [...state.graphics, ...page.graphics],
          graphicsTotal: page.total,
        ),
      );
    }
  });

  Future<void> addGraphic(Graphic graphic) => addGraphics([graphic]);
  Future<void> addGraphics(Iterable<Graphic> graphics) {
    final additions = List<Graphic>.unmodifiable(graphics);
    return _enqueue(() async {
      if (repository case final PagedLibraryRepository paged) {
        await paged.appendLibrary(additions);
        final visible = additions.where(
          (graphic) => graphic.name.toLowerCase().contains(state.graphicsQuery),
        );
        if (!isClosed) {
          emit(
            state.copyWith(
              graphics: [...state.graphics, ...visible],
              graphicsTotal: state.graphicsTotal + visible.length,
            ),
          );
        }
      } else {
        final next = [...state.graphics, ...additions];
        await repository.saveLibrary(next);
        if (!isClosed) {
          emit(state.copyWith(graphics: next, graphicsTotal: next.length));
        }
      }
    });
  }

  Future<void> removeGraphic(String id) => _enqueue(() async {
    final existed = state.graphics.any((graphic) => graphic.id == id);
    if (repository case final PagedLibraryRepository paged) {
      await paged.removeLibraryGraphic(id);
    } else {
      await repository.saveLibrary(
        state.graphics.where((graphic) => graphic.id != id).toList(),
      );
    }
    if (!isClosed) {
      emit(
        state.copyWith(
          graphics: state.graphics.where((graphic) => graphic.id != id),
          graphicsTotal: math.max(0, state.graphicsTotal - (existed ? 1 : 0)),
        ),
      );
    }
  });

  Future<void> renameGraphic(String id, String name) => _enqueue(() async {
    final old = state.graphics.where((graphic) => graphic.id == id).firstOrNull;
    if (repository case final PagedLibraryRepository paged) {
      await paged.renameLibraryGraphic(id, name);
    } else {
      await repository.saveLibrary([
        for (final graphic in state.graphics)
          graphic.id == id ? graphic.copyWith(name: name) : graphic,
      ]);
    }
    if (old == null || isClosed) return;
    final renamed = old.copyWith(name: name);
    final remainsVisible = name.toLowerCase().contains(state.graphicsQuery);
    emit(
      state.copyWith(
        graphics: [
          for (final graphic in state.graphics)
            if (graphic.id != id) graphic else if (remainsVisible) renamed,
        ],
        graphicsTotal: math.max(
          0,
          state.graphicsTotal - (remainsVisible ? 0 : 1),
        ),
      ),
    );
  });

  Future<LibraryCleanupResult> cleanupInvalidGraphics(
    Future<bool> Function(Graphic graphic) isValid,
  ) async {
    late LibraryCleanupResult cleanup;
    await _enqueue(() async {
      final all = await repository.library();
      final valid = <Graphic>[];
      final removed = <Graphic>[];
      for (final graphic in all) {
        if (await isValid(graphic)) {
          valid.add(graphic);
        } else {
          removed.add(graphic);
        }
      }
      cleanup = LibraryCleanupResult(removed);
      if (removed.isEmpty) return;
      await repository.saveLibrary(valid);
      if (!isClosed) {
        final matching = valid
            .where(
              (graphic) =>
                  graphic.name.toLowerCase().contains(state.graphicsQuery),
            )
            .toList();
        final limit = math.max(20, state.graphics.length);
        emit(
          state.copyWith(
            graphics: matching.take(limit),
            graphicsTotal: matching.length,
          ),
        );
      }
    });
    return cleanup;
  }

  Future<void> addTemplate(Scene scene) =>
      _changeTemplates((all) => [...all, scene.copyWith(id: newId())]);
  Future<void> removeTemplate(String id) =>
      _changeTemplates((all) => all.where((s) => s.id != id).toList());
  Future<void> renameTemplate(String id, String name) => _changeTemplates(
    (all) => [for (final s in all) s.id == id ? s.copyWith(name: name) : s],
  );
  Future<void> _changeTemplates(List<Scene> Function(List<Scene>) change) =>
      _enqueue(() async {
        final next = change(state.templates);
        await repository.saveTemplates(next);
        if (!isClosed) emit(state.copyWith(templates: next));
      });
}
