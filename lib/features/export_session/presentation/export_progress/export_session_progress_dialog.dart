import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../export/export_dialog.dart';
import '../../application/export_session_cubit.dart';

class ExportSessionProgressDialog extends StatelessWidget {
  const ExportSessionProgressDialog({super.key, required this.session});

  final ExportSessionCubit session;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ExportSessionCubit, ExportSessionState>(
        bloc: session,
        builder: (_, state) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: LText(
              state.phase == ExportSessionPhase.delivering
                  ? AppString.savingExport
                  : AppString.exportingVideo,
            ),
            content: ExportProgressContent(progress: state.progress),
            actions: [
              TextButton(
                onPressed:
                    state.phase == ExportSessionPhase.encoding &&
                        !state.cancelRequested
                    ? session.cancel
                    : null,
                child: const LText(AppString.cancelExport),
              ),
            ],
          ),
        ),
      );
}
