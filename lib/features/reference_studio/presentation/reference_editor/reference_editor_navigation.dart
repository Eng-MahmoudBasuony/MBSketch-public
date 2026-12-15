import 'package:flutter/material.dart';

import '../../../../core/document/domain/project.dart';
import '../../domain/sessions/reference_cubit.dart';
import 'reference_dialog.dart';

/// The caller owns the session; this boundary only presents its dialog.
Future<List<Scene>?> showReferenceStudioDialog(
  BuildContext context, {
  required ReferenceCubit cubit,
  required Size canvas,
  Future<List<Scene>?> Function()? onOpenScriptStudio,
}) => showDialog<List<Scene>>(
  context: context,
  barrierDismissible: false,
  builder: (_) => ReferenceDialog(
    cubit: cubit,
    canvas: canvas,
    onOpenScriptStudio: onOpenScriptStudio,
  ),
);
