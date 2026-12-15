import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../script_studio/domain/sessions/studio_cubit.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import 'director_spend_panel.dart';
import '../../../../../l10n/app_strings.dart';
import '../director_cubit.dart';

class DirectorAccountBar extends StatelessWidget {
  const DirectorAccountBar({
    super.key,
    required this.director,
    required this.state,
    required this.studioCubit,
  });
  final DirectorCubit director;
  final DirectorState state;
  final StudioCubit studioCubit;

  @override
  Widget build(BuildContext context) => BlocBuilder<StudioCubit, StudioState>(
    bloc: studioCubit,
    builder: (_, studio) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AppText(
            studio.connection.signedIn
                ? studio.connection.email
                : context.l10n.signChatGpt,
          ),
          if (!studio.connection.signedIn)
            AppButton.secondary(
              onPressed: state.busy || studio.loginPending
                  ? null
                  : studioCubit.login,
              child: AppText(context.l10n.signChatGpt),
            ),
          if (studio.connection.signedIn)
            DropdownButton<String>(
              key: const ValueKey('director-model'),
              value: studio.model.isEmpty ? null : studio.model,
              items: [
                for (final model in studio.connection.models)
                  DropdownMenuItem(value: model, child: AppText(model)),
              ],
              onChanged: state.busy
                  ? null
                  : (value) {
                      if (value != null) studioCubit.selectModel(value);
                    },
            ),
          if (studio.connection.signedIn &&
              (studio.connection.efforts[studio.model]?.isNotEmpty ?? false))
            DropdownButton<String>(
              value: studio.effort,
              items: [
                for (final effort in studio.connection.efforts[studio.model]!)
                  DropdownMenuItem(
                    value: effort,
                    child: AppText(context.localizeMessage(effort)),
                  ),
              ],
              onChanged: state.busy
                  ? null
                  : (value) {
                      if (value != null) studioCubit.selectEffort(value);
                    },
            ),
          AppIconButton(
            tooltip: context.l10n.reconnect,
            onPressed: state.busy || studio.connecting
                ? null
                : studioCubit.connect,
            icon: const Icon(Icons.refresh),
          ),
          if (director.spending != null)
            DirectorSpendPanel(director: director, state: state),
          if (state.busy || studio.message.isNotEmpty)
            AppText(
              (state.busy
                  ? context.localizeMessage(state.stage)
                  : context.localizeMessage(studio.message)),
            ),
        ],
      ),
    ),
  );
}
