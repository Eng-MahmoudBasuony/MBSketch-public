import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../hand_settings/data/custom_hand_calibration.dart';
import '../../../../hand_settings/presentation/hand_picker/hand_gallery.dart';
import '../../../../hand_settings/presentation/hand_picker/widgets/hand_alignment_dialog.dart';
import '../../../../hand_settings/presentation/hand_picker/widgets/hand_selection_card.dart';
import '../video_drawing_settings_cubit.dart';

class VideoHandControls extends StatefulWidget {
  const VideoHandControls({
    super.key,
    required this.draft,
    required this.importing,
    required this.setImporting,
    required this.importCustomHand,
  });
  final VideoDrawingSettingsCubit draft;
  final bool importing;
  final ValueChanged<bool> setImporting;
  final Future<String?> Function()? importCustomHand;
  @override
  State<VideoHandControls> createState() => _VideoHandControlsState();
}

class _VideoHandControlsState extends State<VideoHandControls> {
  bool get importing => widget.importing;
  bool importFailed = false;

  Future<void> importHand() async {
    if (importing) return;
    widget.setImporting(true);
    setState(() => importFailed = false);
    try {
      final encoded = await widget.importCustomHand!();
      if (mounted && encoded != null) {
        final placement = await CustomHandCalibration.fromEncoded(encoded);
        if (mounted) {
          widget.draft.edit(
            hand: 5,
            customHand: encoded,
            customHandPlacement: placement,
          );
        }
      }
    } catch (_) {
      if (mounted) setState(() => importFailed = true);
    } finally {
      if (mounted) widget.setImporting(false);
    }
  }

  Future<void> chooseHand() async {
    final settings = widget.draft.state;
    final hand = await showDialog<int>(
      context: context,
      builder: (_) =>
          HandGallery(selected: settings.hand, customHand: settings.customHand),
    );
    if (!mounted || hand == null) return;
    // The shared gallery can offer importing a custom image; selecting it alone
    // cannot create one. Preserve the existing choice until a valid asset exists.
    if (hand == 5 && settings.customHand == null) return;
    widget.draft.edit(hand: hand);
  }

  Future<void> calibrateHand() async {
    final state = widget.draft.state;
    final value = await showHandAlignment(
      context,
      state.customHand!,
      state.customHandPlacement,
    );
    if (mounted &&
        value != null &&
        state.customHand == widget.draft.state.customHand) {
      widget.draft.edit(customHandPlacement: value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.draft.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BlocSelector<
          VideoDrawingSettingsCubit,
          ProjectSettings,
          (int, String?)
        >(
          bloc: widget.draft,
          selector: (state) => (state.hand, state.customHand),
          builder: (_, selection) => HandSelectionCard(
            hand: selection.$1,
            customHand: selection.$2,
            onTap: () {
              if (!importing) chooseHand();
            },
          ),
        ),
        if (widget.importCustomHand != null)
          AppButton.secondaryIcon(
            onPressed: importing ? null : importHand,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: AppText(context.l10n.importCustomHandPng),
          ),
        if (settings.hand == 5 && settings.customHand != null)
          AppButton.secondaryIcon(
            onPressed: importing ? null : calibrateHand,
            icon: const Icon(Icons.my_location),
            label: AppText(context.l10n.adjustImportedHand),
          ),
        if (importing) const AppLinearProgressIndicator(),
        if (importFailed)
          AppText(context.l10n.couldNotImportDrawingHandChooseValidPngImage),
      ],
    );
  }
}
