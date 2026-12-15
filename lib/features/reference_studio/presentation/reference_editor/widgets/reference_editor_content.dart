import 'package:flutter/material.dart';

import '../../../domain/sessions/reference_cubit.dart';
import 'reference_board_review.dart';
import 'reference_scene_planner.dart';
import 'reference_script_section.dart';

class ReferenceEditorContent extends StatefulWidget {
  const ReferenceEditorContent({
    super.key,
    required this.state,
    required this.cubit,
    required this.advanced,
  });
  final ReferenceState state;
  final ReferenceCubit cubit;
  final bool advanced;
  @override
  State<ReferenceEditorContent> createState() => _ReferenceEditorContentState();
}

class _ReferenceEditorContentState extends State<ReferenceEditorContent> {
  final script = TextEditingController(), revision = TextEditingController();
  String? selected;
  ({String board, String part})? vectorPreview;
  ({String script, String revision})? cleared;
  // Reselecting the current board or clearing a draft also ends its drag.
  int selectionVersion = 0;
  ReferenceCubit get cubit => widget.cubit;

  @override
  void initState() {
    super.initState();
    if (widget.state.loaded) script.text = widget.state.document.script;
  }

  @override
  void didUpdateWidget(ReferenceEditorContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Restore only once. Progress and generation updates must not replace user edits.
    if (!oldWidget.state.loaded && widget.state.loaded) {
      script.text = widget.state.document.script;
    }
  }

  @override
  void dispose() {
    script.dispose();
    revision.dispose();
    super.dispose();
  }

  void _selectBoard(String id) {
    setState(() {
      selected = id;
      selectionVersion++;
      revision.clear();
    });
  }

  void _togglePreview(String board, String part) {
    final target = (board: board, part: part);
    setState(() => vectorPreview = vectorPreview == target ? null : target);
  }

  Future<void> _clearDraft() async {
    final draft = (script: script.text, revision: revision.text);
    if (!await cubit.clearDraft() || !mounted) return;
    setState(() {
      cleared = draft;
      vectorPreview = null;
      script.clear();
      revision.clear();
      selected = null;
      selectionVersion++;
    });
  }

  Future<void> _undoClear() async {
    if (!await cubit.undoClear() || !mounted) return;
    setState(() {
      script.text = cleared?.script ?? cubit.state.document.script;
      revision.text = cleared?.revision ?? '';
      selected = null;
      cleared = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final boards = state.document.boards;
    final board =
        boards.where((b) => b.id == selected).firstOrNull ?? boards.firstOrNull;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReferenceScriptSection(
                state: state,
                cubit: cubit,
                script: script,
                onClear: _clearDraft,
                onUndo: _undoClear,
              ),
              ReferenceScenePlanner(
                state: state,
                cubit: cubit,
                script: script,
                selectedId: board?.id,
                onSelected: _selectBoard,
                onPlanned: (id) => setState(() => selected = id),
              ),
              if (board != null)
                ReferenceBoardReview(
                  key: ValueKey((board.id, selectionVersion)),
                  board: board,
                  previewPart: vectorPreview?.board == board.id
                      ? vectorPreview?.part
                      : null,
                  onTogglePreview: (part) => _togglePreview(board.id, part),
                  cubit: cubit,
                  state: state,
                  advanced: widget.advanced,
                  revision: revision,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
