import 'package:flutter/material.dart';

import '../../../../core/media/audio_playback.dart';
import '../../domain/sessions/scene_sync_cubit.dart';
import '../../domain/sync_input_selection.dart';
import 'scene_sync_dialog.dart';

Future<void> showSceneSyncDialog(
  BuildContext context, {
  required SceneSyncCubit cubit,
  required AudioPlayback audio,
  required SyncInputSelection inputs,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => SceneSyncDialog(cubit: cubit, audio: audio, inputs: inputs),
);
