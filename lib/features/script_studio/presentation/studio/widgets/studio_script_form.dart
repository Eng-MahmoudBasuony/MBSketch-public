part of '../studio_dialog.dart';

class _StudioScriptForm extends StatelessWidget {
  const _StudioScriptForm({
    required this.controls,
    required this.state,
    required this.script,
    required this.brief,
    required this.onChanged,
    required this.onPlan,
  });
  final Widget controls;
  final StudioState state;
  final TextEditingController script, brief;
  final ValueChanged<String> onChanged;
  final VoidCallback onPlan;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      controls,
      const SizedBox(height: 16),
      AppText(
        context.l10n.planFirstReuseApprovedDrawingsThenGenerateOnlyWhatMissing,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      AppText(
        context
            .l10n
            .codexReceivesScriptBriefMatchingLibraryDescriptionsWhenYouGenerateUsesChat,
      ),
      const SizedBox(height: 16),
      AppTextField(
        controller: script,
        enabled: !state.busy,
        minLines: 6,
        maxLines: 14,
        maxLength: 24000,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: context.l10n.videoScript,
          alignLabelWithHint: true,
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      AppTextField(
        controller: brief,
        enabled: !state.busy,
        minLines: 2,
        maxLines: 4,
        maxLength: 2000,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: context.l10n.audienceStyleRecurringCharacters,
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      AppText(
        (state.document.design.style == sketchStudioStyle
            ? context
                  .l10n
                  .coloredSketchnoteEditableTextSvgColorsAppearOnCompletion
            : context
                  .l10n
                  .whiteboardClassicEditableSvgDrawingsOriginalColorsAppearOnCompletion),
      ),
      const SizedBox(height: 16),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton.primaryIcon(
          onPressed: state.busy ? null : onPlan,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: AppText(context.l10n.planScenes),
        ),
      ),
    ],
  );
}
