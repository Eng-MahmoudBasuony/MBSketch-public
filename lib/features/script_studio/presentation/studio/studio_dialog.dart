import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/platform/pick_bytes.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_profiles/domain/design_profile.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../../reference_studio/domain/reference_scene_repair.dart';
import '../../../reference_studio/presentation/reference_editor/reference_studio_route.dart';
import '../../../text_editing/presentation/text_editor/text_font_route.dart';
import '../../domain/sessions/studio_cubit.dart';
import '../../domain/studio_document.dart';
import '../../domain/studio_typography.dart';
import 'widgets/studio_approved_library.dart';
import 'widgets/studio_connection_bar.dart';
import 'widgets/studio_design_controls.dart';
import 'widgets/studio_element_name.dart';
import 'widgets/studio_scene_review.dart';

part 'widgets/studio_script_form.dart';
part 'widgets/studio_drawing_dialogs.dart';
part 'widgets/studio_approval_bar.dart';
part 'studio_design_actions.dart';
part 'studio_scene_actions.dart';
part 'widgets/studio_workspace.dart';

part 'studio_content.dart';

class StudioDialog extends StatefulWidget {
  const StudioDialog({
    super.key,
    required this.cubit,
    required this.settings,
    required this.artworks,
    this.existingSceneIds = const {},
    this.visualReference,
  });
  final StudioCubit cubit;
  final ProjectSettings settings;
  final ArtworkStore artworks;
  final Set<String> existingSceneIds;
  final String? visualReference;
  @override
  State<StudioDialog> createState() => _StudioDialogState();
}

class _StudioDialogState extends State<StudioDialog> {
  final script = TextEditingController(),
      brief = TextEditingController(),
      revision = TextEditingController(),
      librarySearch = TextEditingController();
  Timer? _saveTimer;
  bool _initialized = false;
  int _page = 0;
  StudioCubit get cubit => widget.cubit;
  @override
  void initState() {
    super.initState();
    if (!cubit.state.loaded) unawaited(cubit.load());
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    script.dispose();
    brief.dispose();
    revision.dispose();
    librarySearch.dispose();
    super.dispose();
  }

  void _inputChanged(String _) {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), () {
      if (!cubit.state.busy && cubit.state.loaded) {
        unawaited(cubit.saveInput(script.text, brief.text));
      }
    });
  }

  Future<void> _close() async {
    if (cubit.state.busy) return;
    _saveTimer?.cancel();
    if (cubit.state.loaded) await cubit.saveInput(script.text, brief.text);
    if (mounted && (cubit.state.message.isEmpty || !cubit.state.loaded)) {
      Navigator.pop(context);
    }
  }

  Future<void> _plan() async {
    _saveTimer?.cancel();
    final doc = cubit.state.document;
    if (doc.scenes.isNotEmpty &&
        (doc.script != script.text.trim() ||
            doc.brief != brief.text.trim() ||
            doc.design.style != doc.plannedStyle)) {
      final yes = await _confirmPlanReplacement(context);
      if (!mounted || yes != true) return;
    }
    await cubit.plan(script.text, brief.text);
    if (mounted && cubit.state.document.scenes.isNotEmpty) {
      setState(() => _page = 1);
    }
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<StudioCubit, StudioState>(
    bloc: cubit,
    builder: (context, s) {
      if (s.loaded && !_initialized) {
        script.text = s.document.inputScript;
        brief.text = s.document.inputBrief;
        _initialized = true;
      }
      final pending = s.document.approved.difference(widget.existingSceneIds);
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_close());
        },
        child: _StudioWorkspace(
          state: s,
          cubit: cubit,
          page: _page,
          onPage: (value) => setState(() => _page = value),
          onClose: _close,
          onReference: s.busy || !s.loaded
              ? null
              : () => _openReference(context, s),
          onAdd: s.busy || pending.isEmpty ? null : () => _addApproved(context),
          child: _content(context, s),
        ),
      );
    },
  );
}
