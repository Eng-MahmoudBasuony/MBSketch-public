import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/export_destination.dart';
import '../../../../core/document/domain/project.dart';
import '../../domain/export_delivery.dart';
import 'platform_export_cubit.dart';
import 'widgets/platform_destination_content.dart';

export 'widgets/export_mode_switch.dart' show ExportModeSwitch;

/// Attaches immutable document inputs to the borrowed export-session owner.
/// Rendering consumes prepared state; this view owns no delivery policy.
class PlatformDestinationDialog extends StatefulWidget {
  const PlatformDestinationDialog({
    super.key,
    required this.project,
    required this.duration,
    required this.mp4,
    required this.onPrepare,
  });
  final DoodleProject project;
  final double duration;
  final bool mp4;
  final Future<bool> Function(ExportDestination, OutputBinding) onPrepare;
  @override
  State<PlatformDestinationDialog> createState() =>
      _PlatformDestinationDialogState();
}

class _PlatformDestinationDialogState extends State<PlatformDestinationDialog> {
  late PlatformExportCubit cubit;
  bool configured = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = context.watch<PlatformExportCubit>();
    if (configured && !identical(next, cubit)) cubit.releaseProjection(this);
    cubit = next;
    configured = true;
    configure();
  }

  @override
  void didUpdateWidget(PlatformDestinationDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    configure();
  }

  void configure() =>
      cubit.configure(this, widget.project, widget.duration, widget.mp4);

  @override
  void dispose() {
    if (configured) cubit.releaseProjection(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<PlatformExportCubit, PlatformExportState>(
        bloc: cubit,
        builder: (context, state) {
          final projection = state.projection;
          if (projection == null) return const SizedBox.shrink();
          return PlatformDestinationContent(
            projectTitle: widget.project.title,
            settings: widget.project.settings,
            duration: widget.duration,
            state: state,
            projection: projection,
            onToggle: cubit.toggle,
            onChoose: cubit.choose,
            onPrepare: (bindings) => cubit.prepare(
              bindings,
              (binding) => widget.onPrepare(binding.destination, binding),
            ),
          );
        },
      );
}
