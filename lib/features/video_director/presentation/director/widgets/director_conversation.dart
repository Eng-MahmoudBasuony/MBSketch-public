import 'package:flutter/material.dart';

import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/typography/app_selectable_text.dart';
import '../../../../../l10n/app_strings.dart';
import '../director_cubit.dart';

class DirectorConversation extends StatelessWidget {
  const DirectorConversation({super.key, required this.state});
  final DirectorState state;

  @override
  Widget build(BuildContext context) => ListView.builder(
    key: const ValueKey('director-conversation'),
    itemCount: state.session.messages.isEmpty
        ? 1
        : state.session.messages.length,
    itemBuilder: (_, index) {
      if (state.session.messages.isEmpty) {
        return AppText(
          context
              .l10n
              .describeVideoPasteScriptAttachRecordingDiscussDirectionAskDirectorCreateIt,
        );
      }
      final m = state.session.messages[index];
      if (m.role == 'tool' || m.text.isEmpty) {
        return const SizedBox.shrink();
      }
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.label(
                (m.role == 'user'
                    ? context.l10n.you
                    : context.l10n.videoDirector),
              ),
              const SizedBox(height: 6),
              AppSelectableText(m.text),
            ],
          ),
        ),
      );
    },
  );
}
