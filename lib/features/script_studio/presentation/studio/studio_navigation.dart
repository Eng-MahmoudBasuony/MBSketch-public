import 'package:flutter/material.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../domain/sessions/studio_cubit.dart';
import 'studio_dialog.dart';

Future<List<Scene>?> showScriptStudioDialog(
  BuildContext context, {
  required StudioCubit cubit,
  required ProjectSettings settings,
  required ArtworkStore artworks,
  required Set<String> existingSceneIds,
  String? visualReference,
}) => showDialog<List<Scene>>(
  context: context,
  barrierDismissible: false,
  builder: (_) => StudioDialog(
    cubit: cubit,
    settings: settings,
    artworks: artworks,
    existingSceneIds: existingSceneIds,
    visualReference: visualReference,
  ),
);
