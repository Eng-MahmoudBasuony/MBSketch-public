import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../../../app/lifecycle/application_exit_review.dart';
import '../../application/video_workspace_files.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

enum _ExitChoice { save, discard }

/// Route interaction only. File preparation, mutations and resource teardown
/// belong to the borrowed file/document owners, not to this confirmation view.
class VideoWorkspaceExitGuard extends StatefulWidget {
  const VideoWorkspaceExitGuard({
    super.key,
    required this.files,
    required this.child,
    this.operationBusy,
    this.registerAppExit,
  });
  final VideoWorkspaceFiles files;
  final Widget child;
  final bool Function()? operationBusy;
  final RegisterWorkspaceExitReview? registerAppExit;
  @override
  State<VideoWorkspaceExitGuard> createState() =>
      _VideoWorkspaceExitGuardState();
}

class _VideoWorkspaceExitGuardState extends State<VideoWorkspaceExitGuard> {
  bool reviewing = false;
  bool permitExit = false;
  AppLifecycleListener? _exitListener;
  void Function()? _unregisterExit;

  @override
  void initState() {
    super.initState();
    _registerExit();
  }

  void _registerExit() {
    final register = widget.registerAppExit;
    if (register != null) {
      _unregisterExit = register(mayLeave);
      return;
    }
    _exitListener = AppLifecycleListener(
      onExitRequested: () async =>
          await mayLeave() ? AppExitResponse.exit : AppExitResponse.cancel,
    );
  }

  @override
  void didUpdateWidget(covariant VideoWorkspaceExitGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.registerAppExit != widget.registerAppExit) {
      _exitListener?.dispose();
      _exitListener = null;
      _unregisterExit?.call();
      _unregisterExit = null;
      _registerExit();
    }
  }

  @override
  void dispose() {
    _exitListener?.dispose();
    _unregisterExit?.call();
    super.dispose();
  }

  Future<bool> mayLeave() async {
    if (reviewing ||
        widget.files.state.choosing ||
        (widget.operationBusy?.call() ?? false)) {
      return false;
    }
    reviewing = true;
    try {
      final owner = widget.files.state.save;
      if (owner == null) return true;
      if (owner.state.saving) return false;
      if (!owner.hasUnsavedChanges) return true;
      final busy = widget.files.state.choosing || owner.state.saving;
      final choice = await showDialog<_ExitChoice>(
        context: context,
        builder: (context) => AppDialog.alert(
          title: AppText(context.l10n.unsavedChanges),
          content: AppText(
            context.l10n.saveVideoAnnotationDocumentBeforeLeaving,
          ),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.of(context).pop(),
              child: AppText(context.l10n.cancel),
            ),
            AppButton.text(
              onPressed: busy
                  ? null
                  : () => Navigator.of(context).pop(_ExitChoice.discard),
              child: AppText(context.l10n.discard),
            ),
            AppButton.primary(
              onPressed: busy
                  ? null
                  : () => Navigator.of(context).pop(_ExitChoice.save),
              child: AppText(context.l10n.save),
            ),
          ],
        ),
      );
      if (!mounted || choice == null) return false;
      // A modal choice applies only to the document that was reviewed. Work
      // started elsewhere while it was open must finish before resources exit.
      if (widget.files.state.save != owner ||
          widget.files.state.choosing ||
          owner.state.saving ||
          (widget.operationBusy?.call() ?? false)) {
        return false;
      }
      if (choice == _ExitChoice.save) {
        final success = await widget.files.save();
        if (!mounted) return false;
        if (!success || owner.hasUnsavedChanges) {
          // Dismissing the destination picker is an intentional cancellation,
          // not a write failure. Keep the draft and route without a false error.
          if (success ||
              widget.files.state.error != null ||
              owner.state.error != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: AppText(
                  (success
                      ? context.l10n.newEditsStillUnsaved
                      : context
                            .l10n
                            .videoDocumentCouldNotSavedPreviousFileUnchanged),
                ),
              ),
            );
          }
          return false;
        }
      }
      return widget.files.state.save == owner &&
          !widget.files.state.choosing &&
          !owner.state.saving &&
          !(widget.operationBusy?.call() ?? false);
    } finally {
      reviewing = false;
    }
  }

  Future<void> reviewExit() async {
    if (await mayLeave() && mounted) {
      setState(() => permitExit = true);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<void>(
    // Check current owners on the exit intent rather than caching a clean/busy
    // decision at build time. Export state can change without rebuilding this
    // file guard; a clean document still needs its active operations protected.
    canPop: permitExit,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) reviewExit();
    },
    child: widget.child,
  );
}
