import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_selectable_text.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/sessions/reference_cubit.dart';

class ReferenceActionMessage extends StatelessWidget {
  const ReferenceActionMessage({super.key, required this.state});
  final ReferenceState state;
  @override
  Widget build(BuildContext context) {
    final failure = state.generationFailure;
    return Padding(
      key: const ValueKey('reference-action-message'),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 130),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(
                context.localizeMessage(state.message),
                textAlign: TextAlign.center,
              ),
              if (failure != null) ...[
                AppText(
                  context.l10n.generationStageValue(
                    context.localizeMessage(failure.stageLabel),
                  ),
                ),
                AppSelectableText(context.l10n.diagnosticCode(failure.code)),
              ],
              if (state.details?.isNotEmpty ?? false)
                AppText(state.details!, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
