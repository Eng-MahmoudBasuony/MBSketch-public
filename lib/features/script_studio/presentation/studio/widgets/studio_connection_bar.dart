import 'package:flutter/material.dart';

import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/sessions/studio_cubit.dart';

class StudioConnectionBar extends StatelessWidget {
  const StudioConnectionBar({
    super.key,
    required this.state,
    required this.cubit,
  });
  final StudioState state;
  final StudioCubit cubit;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .3,
    ),
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppButton.secondaryIcon(
              onPressed: state.busy || state.connecting ? null : cubit.connect,
              icon: Icon(
                state.connection.signedIn
                    ? Icons.check_circle_outline
                    : Icons.link,
              ),
              label: AppText(
                (state.connection.signedIn
                    ? context.l10n.refreshConnection
                    : context.l10n.connectCodex),
              ),
            ),
            if (!state.connection.signedIn)
              AppButton.text(
                onPressed: state.busy || state.loginPending || state.connecting
                    ? null
                    : cubit.login,
                child: AppText(context.l10n.signChatGpt),
              ),
            if (state.connection.signedIn) ...[
              AppText(
                context.l10n.signedAs(
                  state.connection.email.isEmpty
                      ? 'ChatGPT'
                      : state.connection.email,
                ),
              ),
              if (state.connection.plan.isNotEmpty)
                AppText(context.l10n.plan(state.connection.plan)),
              AppButton.text(
                onPressed: state.busy ? null : cubit.logout,
                child: AppText(context.l10n.signOut),
              ),
            ],
            if (state.connection.models.isNotEmpty) AppText(context.l10n.model),
            if (state.connection.models.isNotEmpty)
              DropdownButton<String>(
                key: const ValueKey('studio-model'),
                value: state.model,
                items: [
                  for (final m in state.connection.models)
                    DropdownMenuItem(value: m, child: AppText(m)),
                ],
                onChanged: state.busy
                    ? null
                    : (v) {
                        if (v != null) cubit.selectModel(v);
                      },
              ),
            if ((state.connection.efforts[state.model] ?? []).isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(context.l10n.reasoningEffort),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    key: const ValueKey('studio-effort'),
                    value: state.effort,
                    items: [
                      for (final effort
                          in state.connection.efforts[state.model]!)
                        DropdownMenuItem(
                          value: effort,
                          child: AppText(switch (effort) {
                            'none' => context.l10n.effortNone,
                            'minimal' => context.l10n.effortMinimal,
                            'low' => context.l10n.effortLow,
                            'medium' => context.l10n.effortMedium,
                            'high' => context.l10n.effortHigh,
                            'xhigh' => context.l10n.effortXhigh,
                            'max' => context.l10n.effortMax,
                            'ultra' => context.l10n.effortUltra,
                            _ => effort,
                          }),
                        ),
                    ],
                    onChanged: state.busy
                        ? null
                        : (value) {
                            if (value != null) {
                              cubit.selectEffort(value);
                            }
                          },
                  ),
                ],
              ),
            AppText(
              context.l10n.tokensSessionOut(
                state.inputTokens,
                state.outputTokens,
              ),
            ),
            if (state.busy)
              AppButton.textIcon(
                onPressed: cubit.cancel,
                icon: const Icon(Icons.stop),
                label: AppText(context.l10n.stop),
              ),
          ],
        ),
      ),
    ),
  );
}
