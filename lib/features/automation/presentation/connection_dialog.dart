import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../l10n/app_strings.dart';
import '../../design_system/presentation/buttons/app_button.dart';
import '../../design_system/presentation/buttons/app_icon_button.dart';
import '../../design_system/presentation/dialogs/app_dialog.dart';
import '../../design_system/presentation/typography/app_text.dart';
import '../domain/editor_grant.dart';
import '../domain/editor_edits.dart';
import 'edit_review.dart';
import 'connection_art.dart';
import 'connection_cubit.dart';
import 'connection_setup.dart';

part 'widgets/access_choice.dart';
part 'widgets/connection_permissions.dart';
part 'widgets/connection_controls.dart';

Future<void> showEditorConnection(
  BuildContext context,
  ConnectionCubit connection,
) => showDialog<void>(
  context: context,
  builder: (_) => _ConnectionDialog(connection),
);

class _ConnectionDialog extends StatefulWidget {
  const _ConnectionDialog(this.connection);
  final ConnectionCubit connection;
  @override
  State<_ConnectionDialog> createState() => _ConnectionDialogState();
}

class _ConnectionDialogState extends State<_ConnectionDialog> {
  bool _visual = true;
  bool _visualSync = false;
  EditAccess _access = EditAccess.readOnly;
  void _start() {
    final navigator = Navigator.of(context, rootNavigator: true);
    final client = _client.label(context);
    widget.connection.start(
      visual: _visual,
      visualSync: _visualSync,
      client: _client,
      access: _access,
      onReview: (request) => showEditReview(navigator, request, client),
    );
  }

  late DesktopClient _client = widget.connection.client;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final connection = widget.connection;
    return AppDialog.surface(
      backgroundColor: colors.panel,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: colors.line),
      ),
      constraints: const BoxConstraints(maxWidth: 806),
      child: BlocConsumer<ConnectionCubit, ConnectionPhase>(
        bloc: connection,
        listener: (_, phase) {
          if (phase == ConnectionPhase.off) {
            _access = EditAccess.readOnly;
            _visual = true;
            _visualSync = false;
          }
        },
        builder: (context, phase) => LayoutBuilder(
          builder: (context, box) {
            final compact =
                box.maxWidth < 710 ||
                MediaQuery.textScalerOf(context).scale(16) > 20;
            final art = ConnectionArt(
              phase: phase,
              client: _client,
              project: connection.projectTitle,
              compact: compact,
            );
            final content = _ConnectionControls(
              connection: connection,
              phase: phase,
              client: _client,
              access: _access,
              visual: _visual,
              onStart: _start,
              onClient: (client) => setState(() => _client = client),
              sync: (_visualSync, (bool v) => setState(() => _visualSync = v)),
              onVisual: (v) => setState(() => _visual = v),
              onAccess: (mode) => setState(() {
                if (mode == EditAccess.readOnly) _visualSync = false;
                _access = mode;
                if (mode != EditAccess.readOnly) _visual = true;
              }),
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.all(10),
              child: compact
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        art,
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                          child: content,
                        ),
                      ],
                    )
                  : Stack(
                      children: [
                        PositionedDirectional(
                          start: 0,
                          top: 0,
                          bottom: 0,
                          width: 294,
                          child: art,
                        ),
                        Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            326,
                            16,
                            22,
                            22,
                          ),
                          child: content,
                        ),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }
}
