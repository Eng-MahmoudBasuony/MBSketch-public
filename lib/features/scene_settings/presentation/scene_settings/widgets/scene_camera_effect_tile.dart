import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../scene_settings_cubit.dart';

/// Renders one prepared camera/focus row; the draft owner handles its commands.
class SceneCameraEffectTile extends StatelessWidget {
  const SceneCameraEffectTile({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final SceneCameraEffectItem item;
  final VoidCallback onEdit, onDelete;

  String _title(BuildContext context) {
    if (!item.isFocus) {
      return context.l10n.cameraTimeRange(item.camera.start, item.camera.end);
    }
    return item.camera.enabled
        ? context.l10n.focusOnSelection
        : context.l10n.focusDisabled;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      leading: const Icon(Icons.videocam_outlined),
      title: AppText(_title(context)),
      subtitle: AppText('${item.camera.fromZoom}× → ${item.camera.toZoom}×'),
      trailing: AppIconButton(
        tooltip: context.l10n.delete,
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
      onTap: onEdit,
    ),
  );
}
