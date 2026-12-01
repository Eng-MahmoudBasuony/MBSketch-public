import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../library/application/library_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../library/presentation/library_manager/widgets/library_catalog_grid.dart';
import '../../../drawing/application/drawing_cubit.dart';
import '../../../drawing/domain/drawing_stroke.dart';
import '../../../drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'video_library_draft_cubit.dart';
import '../../application/video_workspace_session.dart';
import '../../domain/annotation_timing.dart';
import '../widgets/video_dialog_viewport.dart';
import '../widgets/video_ink_viewport.dart';

/// Catalog storage and artwork resources remain borrowed. Only this insertion
/// draft and rectangle gesture controller are owned by the dialog.
Future<bool> showVideoLibraryDialog(
  BuildContext context, {
  required VideoWorkspaceSession session,
  required LibraryCubit library,
  required List<Map<String, dynamic>> catalog,
  required Future<Graphic> Function(Map<String, dynamic>) readBuiltIn,
  required Duration drawDuration,
}) async {
  final editing = session.editing.state;
  if (editing.anchor == null || editing.startTime == null) return false;
  final draft = VideoLibraryDraftCubit(
    owner: session.document,
    playback: session.media.playback,
    artwork: session.artwork,
    anchor: editing.anchor!,
    clock: editing.startTime!,
  );
  try {
    return await showDialog<bool>(
          context: context,
          builder: (_) => _VideoLibraryDialog(
            session: session,
            library: library,
            catalog: catalog,
            readBuiltIn: readBuiltIn,
            draft: draft,
            drawDuration: drawDuration,
          ),
        ) ??
        false;
  } finally {
    await draft.close();
  }
}

class _VideoLibraryDialog extends StatefulWidget {
  const _VideoLibraryDialog({
    required this.session,
    required this.library,
    required this.catalog,
    required this.readBuiltIn,
    required this.draft,
    required this.drawDuration,
  });
  final VideoWorkspaceSession session;
  final LibraryCubit library;
  final List<Map<String, dynamic>> catalog;
  final Future<Graphic> Function(Map<String, dynamic>) readBuiltIn;
  final VideoLibraryDraftCubit draft;
  final Duration drawDuration;
  @override
  State<_VideoLibraryDialog> createState() => _VideoLibraryDialogState();
}

class _VideoLibraryDialogState extends State<_VideoLibraryDialog> {
  final drawing = DrawingCubit()..choose(DrawingTool.rectangle);
  final search = TextEditingController();
  Timer? searchDelay;
  int tab = 0;
  bool catalogFailed = false;
  // A library query is an input event, not work repeated by grid rebuilds.
  static const queryDelay = Duration(milliseconds: 250);
  void query(String value) {
    setState(() {});
    searchDelay?.cancel();
    searchDelay = Timer(
      queryDelay,
      () => unawaited(loadCatalog(() => widget.library.searchGraphics(value))),
    );
  }

  Future<void> loadCatalog(Future<void> Function() read) async {
    try {
      await read();
      if (mounted && catalogFailed) setState(() => catalogFailed = false);
    } catch (_) {
      if (mounted) setState(() => catalogFailed = true);
    }
  }

  @override
  void dispose() {
    searchDelay?.cancel();
    search.dispose();
    unawaited(drawing.close());
    super.dispose();
  }

  void confirm() {
    intent(() {
      if (widget.draft.apply(
        AnnotationTiming(
          start: widget.draft.clock,
          drawDuration: widget.drawDuration,
        ),
      )) {
        Navigator.pop(context, true);
      }
    });
  }

  void intent(VoidCallback action) {
    try {
      action();
    } on StateError {
      // The Cubit owns stale validation; leave the existing document intact.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr('The video changed. Reopen library insertion.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<VideoLibraryDraftCubit, VideoLibraryDraftState>(
    bloc: widget.draft,
    builder: (context, state) => AlertDialog(
      title: Text(context.tr('Add a library annotation')),
      content: SizedBox(
        width: 800,
        height: MediaQuery.sizeOf(context).height * .6,
        child: state.graphic == null
            ? Column(
                children: [
                  TextField(
                    controller: search,
                    onChanged: query,
                    decoration: InputDecoration(
                      labelText: context.tr('Search library'),
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                  SegmentedButton<int>(
                    segments: [
                      ButtonSegment(
                        value: 0,
                        label: Text(context.tr('Shapes')),
                      ),
                      ButtonSegment(
                        value: 1,
                        label: Text(context.tr('Graphics')),
                      ),
                    ],
                    selected: {tab},
                    onSelectionChanged: state.preparing || state.stale
                        ? null
                        : (values) => setState(() => tab = values.single),
                  ),
                  if (state.preparing) const LinearProgressIndicator(),
                  if (catalogFailed)
                    Text(context.tr('Library artwork could not be prepared.')),
                  if (state.error != null)
                    Text(
                      context.tr(
                        state.stale
                            ? 'The video changed. Reopen library insertion.'
                            : 'Library artwork could not be prepared.',
                      ),
                    ),
                  Expanded(
                    child: AbsorbPointer(
                      absorbing: state.preparing || state.stale,
                      child: BlocBuilder<LibraryCubit, LibraryState>(
                        bloc: widget.library,
                        builder: (context, library) => LibraryCatalogGrid(
                          catalog: widget.catalog,
                          graphics: library.graphics,
                          tab: tab,
                          filter: search.text.trim().toLowerCase(),
                          hasMore: library.hasMoreGraphics,
                          onLoadMore: () =>
                              loadCatalog(widget.library.loadMoreGraphics),
                          onAddBuiltIn: (item) => widget.draft.choose(
                            () => widget.readBuiltIn(item),
                            useArtworkSize: true,
                          ),
                          onAddSaved: (graphic) => unawaited(
                            widget.draft.choose(() async => graphic),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : SingleChildScrollView(
                child: Column(
                  children: [
                    Text(
                      context.tr(
                        'Draw a box where this annotation should appear. Its proportions are preserved.',
                      ),
                    ),
                    TextButton.icon(
                      onPressed: state.stale
                          ? null
                          : () => intent(widget.draft.reset),
                      icon: const Icon(Icons.arrow_back),
                      label: Text(context.tr('Choose another graphic')),
                    ),
                    VideoDialogViewport(
                      aspectRatio:
                          widget.session.document.state.document.source.width /
                          widget.session.document.state.document.source.height,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final source =
                              widget.session.document.state.document.source;
                          final size = Size(
                            source.width.toDouble(),
                            source.height.toDouble(),
                          );
                          final fit = constraints.maxWidth / size.width;
                          return DrawingSurface(
                            cubit: drawing,
                            sceneId:
                                '${widget.draft.anchor.documentId}:library',
                            boardSize: size,
                            fit: fit,
                            enabled: !state.stale,
                            onStroke: (stroke) {
                              if (stroke.points.length < 2) return;
                              final bounds = Rect.fromPoints(
                                stroke.points.first,
                                stroke.points.last,
                              );
                              if (!bounds.isEmpty) {
                                intent(() => widget.draft.place(bounds));
                              }
                            },
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                VideoInkViewport(
                                  playback: widget.session.media.playback,
                                  ink: widget.session.ink,
                                  renderer: widget.session.renderer,
                                ),
                                IgnorePointer(
                                  child: CustomPaint(
                                    painter: _PlacementPainter(state, fit),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    if (state.stale)
                      Text(
                        context.tr(
                          'The video changed. Reopen library insertion.',
                        ),
                      ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.tr('Cancel')),
        ),
        FilledButton(
          onPressed: state.canApply ? confirm : null,
          child: Text(context.tr('Add annotation')),
        ),
      ],
    ),
  );
}

/// Completed artwork preview borrows the same prepared picture used by ink.
/// Geometry is updated on completed box gestures, never decoded per frame.
class _PlacementPainter extends CustomPainter {
  const _PlacementPainter(this.state, this.fit);
  final VideoLibraryDraftState state;
  final double fit;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = state.bounds, artwork = state.artwork;
    if (bounds == null || artwork == null || state.stale) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(fit);
    canvas.translate(bounds.center.dx, bounds.center.dy);
    canvas.rotate(state.graphic!.rotation);
    canvas.translate(-bounds.width / 2, -bounds.height / 2);
    canvas.scale(
      bounds.width / artwork.size.width,
      bounds.height / artwork.size.height,
    );
    artwork.paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlacementPainter old) =>
      !identical(state, old.state) || fit != old.fit;
}
