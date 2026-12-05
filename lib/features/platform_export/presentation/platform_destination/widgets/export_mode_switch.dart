import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../platform_export_cubit.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class ExportModeSwitch extends StatelessWidget {
  const ExportModeSwitch({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: SegmentedButton<bool>(
      segments: [
        ButtonSegment(value: true, label: AppText(context.l10n.platforms)),
        ButtonSegment(value: false, label: AppText(context.l10n.editingFiles)),
      ],
      selected: {context.watch<PlatformExportCubit>().state.platforms},
      onSelectionChanged: (v) =>
          context.read<PlatformExportCubit>().mode(v.single),
    ),
  );
}
