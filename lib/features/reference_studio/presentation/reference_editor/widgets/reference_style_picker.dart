import 'package:flutter/material.dart';

import '../../../../../core/generation/domain/studio_design.dart';
import '../../../../../core/platform/pick_bytes.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_profiles/presentation/profiles/widgets/design_profile_picker.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/sessions/reference_cubit.dart';
import 'reference_encoded_image.dart';

class ReferenceStylePicker extends StatelessWidget {
  const ReferenceStylePicker({
    super.key,
    required this.state,
    required this.cubit,
  });
  final ReferenceState state;
  final ReferenceCubit cubit;
  @override
  Widget build(BuildContext context) {
    final doc = state.document;
    return Wrap(
      spacing: 16,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (doc.reference != null)
          SizedBox(
            width: 220,
            height: 130,
            child: ReferenceEncodedImage(
              data: doc.reference!,
              fit: BoxFit.contain,
            ),
          ),
        AppButton.secondaryIcon(
          onPressed: state.busy
              ? null
              : () async {
                  final file = await pickBytes(['png', 'jpg', 'jpeg', 'webp']);
                  if (context.mounted && file != null) {
                    await cubit.setReference(file.$1, file.$2);
                  }
                },
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: AppText(context.l10n.chooseVisualReference),
        ),
        DesignProfilePicker(
          profile: doc.profile,
          design: doc.profile?.design ?? const StudioDesign(),
          enabled: !state.busy,
          onSelect: (choose) async {
            final snapshot = cubit.state.document;
            final profile = await choose();
            if (!context.mounted ||
                profile == null ||
                cubit.state.document != snapshot) {
              return;
            }
            await cubit.setProfile(profile);
          },
        ),
        if (doc.profile == null) AppText(doc.referenceName),
      ],
    );
  }
}
