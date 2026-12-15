import 'package:flutter/material.dart';

import '../../../domain/director_reference.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../../l10n/app_strings.dart';
import '../director_cubit.dart';

class DirectorScopeControls extends StatelessWidget {
  const DirectorScopeControls({
    super.key,
    required this.director,
    required this.state,
  });
  final DirectorCubit director;
  final DirectorState state;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SegmentedButton<DirectorIntent>(
        segments: [
          ButtonSegment(
            value: DirectorIntent.discuss,
            label: AppText(context.l10n.discuss),
          ),
          ButtonSegment(
            value: DirectorIntent.produce,
            label: AppText(context.l10n.createEdit),
          ),
        ],
        selected: {state.intent},
        onSelectionChanged: state.busy
            ? null
            : (values) => director.setIntent(values.single),
      ),
      const SizedBox(height: 8),
      DropdownButtonFormField<DirectorEditScope>(
        key: const ValueKey('director-edit-scope'),
        isExpanded: true,
        initialValue: state.editScope,
        decoration: InputDecoration(labelText: context.l10n.editScope),
        items: [
          DropdownMenuItem(
            value: DirectorEditScope.request,
            child: AppText(
              context.l10n.elementsNamedShownRequest,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          DropdownMenuItem(
            value: DirectorEditScope.selection,
            child: AppText(context.l10n.selectedElementsOnly),
          ),
          DropdownMenuItem(
            value: DirectorEditScope.scene,
            child: AppText(context.l10n.currentScene),
          ),
        ],
        onChanged: state.busy
            ? null
            : (value) {
                if (value != null) director.setEditScope(value);
              },
      ),
    ],
  );
}
