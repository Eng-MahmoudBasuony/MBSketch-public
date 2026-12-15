import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/sessions/reference_cubit.dart';
import 'reference_board_selector.dart';
import 'reference_prompt.dart';
import 'reference_scene_options.dart';

class ReferenceScenePlanner extends StatefulWidget {
  const ReferenceScenePlanner({
    super.key,
    required this.cubit,
    required this.state,
    required this.script,
    required this.selectedId,
    required this.onSelected,
    required this.onPlanned,
  });
  final ReferenceCubit cubit;
  final ReferenceState state;
  final TextEditingController script;
  final String? selectedId;
  final ValueChanged<String> onSelected;
  final ValueChanged<String?> onPlanned;
  @override
  State<ReferenceScenePlanner> createState() => _ReferenceScenePlannerState();
}

class _ReferenceScenePlannerState extends State<ReferenceScenePlanner> {
  ReferenceCubit get cubit => widget.cubit;
  int sceneCount = 0, sceneTransition = 3;
  @override
  void initState() {
    super.initState();
    if (widget.state.loaded) _restore();
  }

  @override
  void didUpdateWidget(ReferenceScenePlanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.state.loaded && widget.state.loaded) _restore();
  }

  void _restore() {
    final doc = widget.state.document;
    sceneCount = doc.requestedSceneCount;
    sceneTransition = doc.boards.isEmpty ? 3 : doc.sceneTransition;
  }

  Future<void> _changeTransition(int value) async {
    setState(() => sceneTransition = value);
    await cubit.setSceneTransition(value);
    if (mounted) {
      setState(() => sceneTransition = cubit.state.document.sceneTransition);
    }
  }

  Future<void> _plan() async {
    await cubit.plan(
      widget.script.text,
      sceneCount: sceneCount,
      transition: sceneTransition,
    );

    if (!mounted) return;
    final boards = cubit.state.document.boards;
    widget.onPlanned(boards.where((b) => !b.approved).firstOrNull?.id);
  }

  Future<void> _addScene() async {
    final brief = await showReferencePrompt(
      context,
      context.l10n.describeNextScene,
    );
    if (brief == null || brief.isEmpty || !mounted) return;
    final countBefore = cubit.state.document.boards.length;
    await cubit.addScene(brief, transition: sceneTransition);
    if (mounted && cubit.state.document.boards.length > countBefore) {
      widget.onSelected(cubit.state.document.boards.last.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final doc = state.document;
    final canPlan = state.loaded && !state.busy && doc.reference != null;
    final approved = doc.boards.where((b) => b.approved).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReferenceSceneOptions(
          sceneCount: sceneCount,
          sceneTransition: sceneTransition,
          busy: state.busy,
          onCountChanged: (value) => setState(() => sceneCount = value),
          onTransitionChanged: _changeTransition,
        ),
        const SizedBox(height: 8),
        AppText(
          context.l10n.eachSceneComposedApprovedIndependentlyThenAddedOrder,
        ),
        if (approved > 0)
          AppText(
            context
                .l10n
                .planningAgainKeepsApprovedScenesAddsNewPlanUseAddSceneContinue,
          ),
        const SizedBox(height: 8),
        AppButton.primary(
          onPressed: canPlan ? _plan : null,
          child: AppText(context.l10n.planReferenceScenes),
        ),
        if (state.message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: AppText(context.localizeMessage(state.message)),
          ),
        if (state.busy)
          AppButton.text(
            onPressed: cubit.cancelGeneration,
            child: AppText(context.l10n.stopImageGeneration),
          ),
        const SizedBox(height: 16),
        ReferenceBoardSelector(
          boards: doc.boards,
          selectedId: widget.selectedId,
          busy: state.busy,
          onSelected: widget.onSelected,
        ),
        AppButton.secondaryIcon(
          onPressed: canPlan ? _addScene : null,
          icon: const Icon(Icons.add),
          label: AppText(context.l10n.addScene),
        ),
        if (doc.boards.isNotEmpty)
          AppText(
            '${context.l10n.approvedScenes}: $approved / ${doc.boards.length}. ${context.l10n.onlyApprovedScenesAdded}',
          ),
      ],
    );
  }
}
