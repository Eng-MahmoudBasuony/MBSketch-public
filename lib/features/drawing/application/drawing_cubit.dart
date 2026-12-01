import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/drawing_stroke.dart';
import 'drawing_favorites_cubit.dart';
import 'drawing_recent_colors_cubit.dart';
import 'drawing_palettes_cubit.dart';

class DrawingState {
  const DrawingState({
    this.tool = DrawingTool.select,
    this.style = const DrawingStyle(),
    this.points = const [],
    this.sceneId,
    this.sampleDistance = .5,
    this.pickerOpen = false,
    this.moveOnly = false,
  });
  final DrawingTool tool;
  final DrawingStyle style;
  final List<Offset> points;
  final String? sceneId;
  final double sampleDistance;
  final bool pickerOpen;
  final bool moveOnly;
  bool get enabled => tool != DrawingTool.select && !pickerOpen;
}

/// Pointer drafts are isolated from the document and its undo/plan rebuilds.
class DrawingCubit extends Cubit<DrawingState> {
  DrawingCubit({
    DrawingFavoritesStore? favoritesStore,
    DrawingRecentColorsStore? recentColorsStore,
    DrawingPalettesStore? palettesStore,
  }) : favorites = DrawingFavoritesCubit(store: favoritesStore),
       recentColors = DrawingRecentColorsCubit(store: recentColorsStore),
       palettes = DrawingPalettesCubit(store: palettesStore),
       super(const DrawingState());
  final DrawingFavoritesCubit favorites;
  final DrawingRecentColorsCubit recentColors;
  final DrawingPalettesCubit palettes;
  @override
  Future<void> close() async {
    await Future.wait([
      favorites.close(),
      recentColors.close(),
      palettes.close(),
    ]);
    await super.close();
  }

  static const maxPoints = 4096;

  void choose(DrawingTool tool, {bool moveOnly = false}) => emit(
    DrawingState(
      tool: tool,
      style: state.style,
      pickerOpen: state.pickerOpen,
      moveOnly: tool == DrawingTool.select && moveOnly,
    ),
  );

  void cancelMoveOnly() {
    if (!isClosed && state.moveOnly) choose(DrawingTool.select);
  }

  /// Suspend raw canvas pointer listeners while the anchored palette is open.
  /// Closing the palette must not turn the dismissing gesture into artwork.
  void setPickerOpen(bool open) {
    if (isClosed || state.pickerOpen == open) return;
    emit(
      DrawingState(
        tool: state.tool,
        style: state.style,
        pickerOpen: open,
        moveOnly: state.moveOnly,
      ),
    );
  }

  void configure(DrawingStyle style) {
    if (!style.width.isFinite || style.width < 1 || style.width > 24) return;
    emit(
      DrawingState(
        tool: state.tool,
        style: style,
        pickerOpen: state.pickerOpen,
        moveOnly: state.moveOnly,
      ),
    );
  }

  void cancel() => emit(
    DrawingState(
      tool: state.tool,
      style: state.style,
      pickerOpen: state.pickerOpen,
      moveOnly: state.moveOnly,
    ),
  );

  void begin(Offset point, String sceneId) {
    if (!state.enabled || !point.dx.isFinite || !point.dy.isFinite) return;
    emit(
      DrawingState(
        tool: state.tool,
        style: state.style,
        points: List.unmodifiable([point]),
        sceneId: sceneId,
      ),
    );
  }

  void append(Offset point, {bool endpoint = false}) {
    if (state.points.isEmpty || !point.dx.isFinite || !point.dy.isFinite) {
      return;
    }
    if (point == state.points.last) return;
    if (!endpoint &&
        (point - state.points.last).distance < state.sampleDistance) {
      return;
    }
    var distance = state.sampleDistance;
    var points = state.tool == DrawingTool.freehand
        ? [...state.points, point]
        : [state.points.first, point];
    // Bound exceptionally long gestures without ever building an SVG per move.
    if (points.length > maxPoints) {
      points = [
        for (var i = 0; i < points.length - 1; i += 2) points[i],
        points.last,
      ];
      distance *= 2;
    }
    emit(
      DrawingState(
        tool: state.tool,
        style: state.style,
        points: List.unmodifiable(points),
        sceneId: state.sceneId,
        sampleDistance: distance,
      ),
    );
  }

  DrawingStroke? finish(String sceneId) {
    final draft = state;
    cancel();
    if (draft.sceneId != sceneId || draft.points.length < 2) return null;
    if (draft.points.every((p) => (p - draft.points.first).distance < .5)) {
      return null;
    }
    return DrawingStroke(
      tool: draft.tool,
      style: draft.style,
      points: draft.points,
    );
  }
}
