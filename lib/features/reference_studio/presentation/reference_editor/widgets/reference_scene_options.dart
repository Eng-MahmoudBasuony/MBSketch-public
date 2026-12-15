import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class ReferenceSceneOptions extends StatelessWidget {
  const ReferenceSceneOptions({
    super.key,
    required this.sceneCount,
    required this.sceneTransition,
    required this.busy,
    required this.onCountChanged,
    required this.onTransitionChanged,
  });
  final int sceneCount;
  final int sceneTransition;
  final bool busy;
  final ValueChanged<int> onCountChanged;
  final ValueChanged<int> onTransitionChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 12,
    children: [
      SizedBox(
        width: 230,
        child: DropdownButtonFormField<int>(
          isExpanded: true,
          key: ValueKey('reference-scene-count-$sceneCount'),
          initialValue: sceneCount,
          decoration: InputDecoration(labelText: context.l10n.numberScenes),
          items: [
            DropdownMenuItem(value: 0, child: AppText(context.l10n.fromScript)),
            for (var i = 1; i <= 6; i++)
              DropdownMenuItem(value: i, child: AppText('$i')),
          ],
          onChanged: busy
              ? null
              : (value) {
                  if (value != null) onCountChanged(value);
                },
        ),
      ),
      SizedBox(
        width: 290,
        child: DropdownButtonFormField<int>(
          isExpanded: true,
          key: ValueKey('reference-scene-transition-$sceneTransition'),
          initialValue: sceneTransition,
          decoration: InputDecoration(labelText: context.l10n.betweenScenes),
          items: [
            for (final item in {
              0: context.l10n.projectTransition,
              1: context.l10n.cutEmptyBoard,
              2: context.l10n.fadeEmptyBoard,
              3: context.l10n.wipeEmptyBoard,
            }.entries)
              DropdownMenuItem(value: item.key, child: AppText(item.value)),
          ],
          onChanged: busy
              ? null
              : (value) {
                  if (value != null) onTransitionChanged(value);
                },
        ),
      ),
    ],
  );
}
