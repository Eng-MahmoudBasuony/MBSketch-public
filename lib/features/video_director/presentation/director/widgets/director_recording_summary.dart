part of '../director_dialog.dart';

class _DirectorRecordingSummary extends StatelessWidget {
  const _DirectorRecordingSummary(this.state, this.onRemove);
  final DirectorState state;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: AppText(context.localizeMessage(state.recordingName)),
    subtitle: AppText(
      state.projectAudio
          ? context
                .l10n
                .projectAudioSelectedDirectAudioBacksUpOriginalRebuildsRangeBetweenChosen
          : context.l10n.reviewTranscriptBeforeCreatingScenes,
    ),
    trailing: AppIconButton(
      tooltip: context.l10n.removeRecording,
      onPressed: state.busy ? null : onRemove,
      icon: const Icon(Icons.close),
    ),
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 120),
        child: SingleChildScrollView(
          child: AppSelectableText(state.transcript),
        ),
      ),
    ],
  );
}
