part of '../studio_dialog.dart';

class _StudioWorkspace extends StatelessWidget {
  const _StudioWorkspace({
    required this.state,
    required this.cubit,
    required this.page,
    required this.onPage,
    required this.onClose,
    required this.onReference,
    required this.onAdd,
    required this.child,
  });
  final StudioState state;
  final StudioCubit cubit;
  final int page;
  final ValueChanged<int> onPage;
  final VoidCallback onClose;
  final VoidCallback? onReference, onAdd;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final s = state;
    return AppDialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: AppText(context.l10n.scriptStudio),
          actions: [
            if (!kIsWeb)
              AppButton.textIcon(
                onPressed: onReference,
                icon: const Icon(Icons.palette_outlined),
                label: AppText(context.l10n.visualReferenceStudio),
              ),
            AppIconButton(
              tooltip: context.l10n.close,
              onPressed: s.busy ? null : onClose,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        body: Column(
          children: [
            if (s.busy) const AppLinearProgressIndicator(),
            StudioConnectionBar(state: s, cubit: cubit),
            if (s.message.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Semantics(
                  liveRegion: true,
                  child: AppText(context.localizeMessage(s.message)),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final item in [
                    (0, context.l10n.script),
                    (1, context.l10n.scenesPreview),
                    (2, context.l10n.approvedLibrary),
                  ])
                    ChoiceChip(
                      label: AppText(item.$2),
                      selected: page == item.$1,
                      onSelected: (_) => onPage(item.$1),
                    ),
                ],
              ),
            ),
            const Divider(),
            Expanded(child: child),
            const Divider(height: 1),
            _StudioApprovalBar(count: s.document.approved.length, onAdd: onAdd),
          ],
        ),
      ),
    );
  }
}
