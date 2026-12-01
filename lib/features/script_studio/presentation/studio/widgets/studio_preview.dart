import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/artwork.dart';
import '../../../../../core/rendering/timeline.dart';
import '../../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';
import '../../../domain/studio_document.dart';

class StudioPreview extends StatefulWidget {
  const StudioPreview({
    super.key,
    required this.document,
    required this.scene,
    required this.settings,
    required this.artworks,
  });
  final StudioDocument document;
  final StudioScene scene;
  final ProjectSettings settings;
  final ArtworkStore artworks;
  @override
  State<StudioPreview> createState() => _StudioPreviewState();
}

class _StudioPreviewState extends State<StudioPreview> {
  late Future<ProjectPlan> _plan;
  @override
  void initState() {
    super.initState();
    _build();
  }

  @override
  void didUpdateWidget(StudioPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document != widget.document ||
        oldWidget.scene != widget.scene ||
        oldWidget.settings != widget.settings) {
      _build();
    }
  }

  void _build() {
    _plan = ProjectPlan.build(
      DoodleProject(
        settings: widget.settings,
        scenes: [
          widget.document.buildScene(widget.scene, widget.settings.size),
        ],
      ),
      widget.artworks,
    );
  }

  @override
  Widget build(BuildContext context) =>
      ProjectPlanPreview(plan: _plan, artworks: widget.artworks);
}
