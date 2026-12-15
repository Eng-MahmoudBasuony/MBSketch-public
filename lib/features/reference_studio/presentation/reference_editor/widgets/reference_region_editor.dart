import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/reference_document.dart';
import '../../../domain/sessions/reference_cubit.dart';
import 'reference_board_preview.dart';
import 'reference_prompt.dart';

/// Only the preview needs a rebuild on each drag update.
class ReferenceRegionEditor extends StatefulWidget {
  const ReferenceRegionEditor({
    super.key,
    required this.cubit,
    required this.board,
    required this.advanced,
  });
  final ReferenceCubit cubit;
  final ReferenceBoard board;
  final bool advanced;
  @override
  State<ReferenceRegionEditor> createState() => _ReferenceRegionEditorState();
}

class _ReferenceRegionEditorState extends State<ReferenceRegionEditor> {
  bool selecting = false;
  Offset? start, end;
  @override
  void didUpdateWidget(ReferenceRegionEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.advanced) selecting = false;
  }

  Future<void> _addRegion() async {
    if (start == null || end == null) return;
    final region = Rect.fromPoints(start!, end!);
    if (region.width < .01 || region.height < .01) return;
    final name = await showReferencePrompt(
      context,
      context.l10n.nameImageRegion,
    );
    if (mounted && name != null && name.isNotEmpty) {
      await widget.cubit.addRegion(widget.board.id, name, region);
    }
    if (mounted) {
      setState(() {
        selecting = false;
        start = null;
        end = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ReferenceBoardPreview(
    board: widget.board,
    cubit: widget.cubit,
    selecting: selecting,
    advanced: widget.advanced,
    start: start,
    end: end,
    onSelectionStart: (point) => setState(() {
      start = point;
      end = point;
    }),
    onSelectionUpdate: (point) => setState(() => end = point),
    onSelectionEnd: _addRegion,
    onToggleSelection: () => setState(() => selecting = !selecting),
  );
}
