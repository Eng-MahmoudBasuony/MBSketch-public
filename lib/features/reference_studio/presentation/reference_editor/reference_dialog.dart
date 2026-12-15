import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../domain/sessions/reference_cubit.dart';
import 'widgets/reference_action_message.dart';
import 'widgets/reference_editor_content.dart';
import 'widgets/reference_preparation_footer.dart';
import 'widgets/reference_workspace.dart';

class ReferenceDialog extends StatefulWidget {
  const ReferenceDialog({
    super.key,
    required this.cubit,
    required this.canvas,
    this.onOpenScriptStudio,
  });
  final Future<List<Scene>?> Function()? onOpenScriptStudio;
  final ReferenceCubit cubit;
  final Size canvas;
  @override
  State<ReferenceDialog> createState() => _ReferenceDialogState();
}

class _ReferenceDialogState extends State<ReferenceDialog> {
  bool advanced = false;
  ReferenceCubit get cubit => widget.cubit;
  @override
  void initState() {
    super.initState();
    cubit.load();
  }

  @override
  void didUpdateWidget(ReferenceDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cubit != cubit) {
      advanced = false;
      cubit.load();
    }
  }

  Future<void> _openScriptStudio() async {
    final session = cubit;
    final scenes = await widget.onOpenScriptStudio!();
    if (!mounted || session != cubit || scenes == null) return;
    Navigator.pop(context, scenes);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ReferenceCubit, ReferenceState>(
        bloc: cubit,
        builder: (context, state) {
          return PopScope(
            canPop: !state.busy,
            child: AppDialog.fullscreen(
              child: Scaffold(
                appBar: AppBar(
                  title: AppText(context.l10n.visualReferenceStudio),
                  automaticallyImplyLeading: false,
                  actions: [
                    if (widget.onOpenScriptStudio != null)
                      AppButton.textIcon(
                        onPressed: state.busy ? null : _openScriptStudio,
                        icon: const Icon(Icons.article_outlined),
                        label: AppText(context.l10n.scriptStudio),
                      ),
                    AppIconButton(
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      onPressed: state.busy
                          ? null
                          : () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                body: ReferenceWorkspace(
                  key: ObjectKey(cubit),
                  busy: state.busy,
                  content: ReferenceEditorContent(
                    state: state,
                    cubit: cubit,
                    advanced: advanced,
                  ),
                  feedback: state.message.isNotEmpty
                      ? ReferenceActionMessage(state: state)
                      : null,
                  footer: ReferencePreparationFooter(
                    state: state,
                    cubit: cubit,
                    canvas: widget.canvas,
                    advanced: advanced,
                    onToggleAdvanced: () =>
                        setState(() => advanced = !advanced),
                  ),
                ),
              ),
            ),
          );
        },
      );
}
