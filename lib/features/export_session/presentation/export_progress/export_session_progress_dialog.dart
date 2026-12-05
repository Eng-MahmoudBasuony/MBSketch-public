import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../export/export_dialog.dart';
import '../../application/export_session_cubit.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class ExportSessionProgressDialog extends StatelessWidget {
  const ExportSessionProgressDialog({super.key, required this.session});

  final ExportSessionCubit session;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ExportSessionCubit, ExportSessionState>(
        bloc: session,
        builder: (_, state) => PopScope(
          canPop: false,
          child: AppDialog.alert(
            title: AppText(
              state.phase == ExportSessionPhase.delivering
                  ? context.l10n.savingExport
                  : context.l10n.exportingVideo,
            ),
            content: ExportProgressContent(progress: state.progress),
            actions: [
              AppButton.text(
                onPressed:
                    state.phase == ExportSessionPhase.encoding &&
                        !state.cancelRequested
                    ? session.cancel
                    : null,
                child: AppText(context.l10n.cancelExport),
              ),
            ],
          ),
        ),
      );
}
