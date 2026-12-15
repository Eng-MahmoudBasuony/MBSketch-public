import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../design_system/presentation/images/app_image.dart';
import '../project_preview_service.dart';

/// Loads once per immutable snapshot; late results stay with their request.
class ProjectPreview extends StatefulWidget {
  const ProjectPreview({
    super.key,
    required this.project,
    required this.service,
    this.onOpen,
  });
  final DoodleProject project;
  final ProjectPreviewService service;
  final VoidCallback? onOpen;
  @override
  State<ProjectPreview> createState() => _ProjectPreviewState();
}

class _ProjectPreviewState extends State<ProjectPreview> {
  Future<Uint8List?>? image;
  ScrollPosition? position;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = Scrollable.maybeOf(context)?.position;
    if (position != next) {
      position?.removeListener(_onScroll);
      position = next;
      position?.addListener(_onScroll);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisible());
  }

  void _onScroll() {
    widget.service.noteScroll();
    _checkVisible();
  }

  void _checkVisible() {
    if (!mounted || image != null) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    if (top + box.size.height <= 0 ||
        top >= MediaQuery.sizeOf(context).height) {
      return;
    }
    final request = widget.service.load(widget.project);
    setState(() {
      image = request;
    });
  }

  @override
  void didUpdateWidget(ProjectPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.project, widget.project) ||
        oldWidget.service != widget.service) {
      image = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisible());
    }
  }

  @override
  void dispose() {
    position?.removeListener(_onScroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 2.6,
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: InkWell(
        onTap: widget.onOpen,
        child: FutureBuilder<Uint8List?>(
          future: image,
          builder: (context, snapshot) =>
              snapshot.connectionState == ConnectionState.done &&
                  snapshot.hasData
              ? AppImage.memory(
                  snapshot.data!,
                  fit: BoxFit.contain,
                  gaplessPlayback: false,
                  excludeFromSemantics: true,
                )
              : Center(
                  child: Icon(
                    snapshot.hasError
                        ? Icons.broken_image_outlined
                        : Icons.description_outlined,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
        ),
      ),
    ),
  );
}
