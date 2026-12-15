import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/rendering/renderer.dart';
import '../../domain/scene_snapshot.dart';

enum SnapshotResult { saved, cancelled, busy }

/// Saving a still has its own lifecycle and never updates editor history/time.
class SnapshotCubit extends Cubit<bool> {
  SnapshotCubit({required this.renderer, required this.save}) : super(false);
  final DoodleRenderer renderer;
  final Future<Uri?> Function(String name, Uint8List bytes) save;

  Future<SnapshotResult> capture(SceneSnapshot request) async {
    if (state || isClosed) return SnapshotResult.busy;
    emit(true);
    try {
      final bytes = await request.png(renderer);
      if (isClosed) return SnapshotResult.cancelled;
      final title = request.plan.project.title.replaceAll(
        RegExp(r'[\\/:*?"<>|]'),
        '_',
      );
      final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final result = await save('$title-$stamp.png', bytes);
      return result == null ? SnapshotResult.cancelled : SnapshotResult.saved;
    } finally {
      if (!isClosed) emit(false);
    }
  }
}
