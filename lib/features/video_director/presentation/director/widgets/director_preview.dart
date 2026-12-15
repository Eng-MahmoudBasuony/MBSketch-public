import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/media/audio_playback.dart';
import '../../../../../core/rendering/timeline.dart';
import '../../../../editor/domain/document/editor_cubit.dart';
import '../../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';

class DirectorPreview extends StatefulWidget {
  const DirectorPreview({super.key, required this.editor, required this.audio});
  final EditorCubit editor;
  final AudioPlayback audio;
  @override
  State<DirectorPreview> createState() => _DirectorPreviewState();
}

class _DirectorPreviewState extends State<DirectorPreview> {
  late final StreamSubscription<EditorState> subscription;
  ProjectPlan? plan;
  Future<ProjectPlan>? prepared;
  @override
  void initState() {
    super.initState();
    _accept(widget.editor.state);
    subscription = widget.editor.stream.listen((state) {
      if (!mounted || identical(plan, state.plan)) return;
      setState(() => _accept(state));
    });
  }

  void _accept(EditorState state) {
    plan = state.plan;
    prepared = plan == null ? null : Future.value(plan);
  }

  @override
  void dispose() {
    unawaited(subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: prepared == null
        ? const Center(child: AppProgressIndicator())
        : SingleChildScrollView(
            child: ProjectPlanPreview(
              plan: prepared!,
              artworks: widget.editor.artworks,
              audio: widget.audio,
            ),
          ),
  );
}
