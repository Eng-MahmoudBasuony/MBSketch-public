part of 'editor_window_state.dart';

/// Prepares the current document and hands off the introductory artwork
/// only when the first frame of the destination is ready.
mixin _EditorStartup on _WindowCommands {
  Future<void> initialize() async {
    if (startup.state.status == StartupStatus.failed) {
      await startupArtwork.retryFailed();
    }
    if (mounted) await startup.start();
  }

  @override
  Future<void> prepareStartup(StartupStage stage) async {
    switch (stage) {
      case StartupStage.catalog:
        await startupArtwork.load();
        if (!mounted) return;
        if (!startupArtwork.isReady) {
          throw startupArtwork.error ??
              StateError('Startup artwork unavailable');
        }
        if (!widget.showDemo) await precacheHomeArtwork(context);
        if (!mounted) return;
        catalog = await widget.readCatalog();
      case StartupStage.hands:
        await art.loadHands();
      case StartupStage.library:
        await libraryCubit.load();
        if (!mounted) return;
        librarySubscription ??= libraryCubit.stream.listen((_) {
          if (mounted) setState(() {});
        });
      case StartupStage.recentProjects:
        // Recent-project metadata failures retain their existing nonfatal UI.
        await recentProjects.load();
      case StartupStage.recovery:
        recovery = await store.recovery();
      case StartupStage.editor:
        if (widget.showDemo && !launched) {
          final project = await demo();
          if (!mounted) return;
          editor.load(project);
          launched = true;
          if (editor.state.busy) {
            await editor.stream.firstWhere((state) => !state.busy);
          }
        } else {
          if (widget.showDemo && launched) {
            await art.discardFailedLoadsFor(
              editor.state.project.scenes.expand((scene) => scene.graphics),
            );
            if (!mounted) return;
          }
          await editor.rebuild();
        }
        if (!mounted) return;
        final current = editor.state;
        if (current.busy ||
            current.error != null ||
            !identical(current.plan?.project, current.project)) {
          throw StateError(
            current.error ?? localize(AppString.unablePrepareDrawingSpace),
          );
        }
        final reconciliation = PlaybackReconciliation(
          current,
          playbackScope,
          drawing,
          _bindings.playback.stop,
        );
        subscription ??= editor.stream.listen((s) {
          layerReveal.validate(
            s.scene.id,
            s.selection,
            s.scene.graphics.map((g) => g.id),
          );
          reconciliation.reconcile(
            s,
            preview: preview,
            rangeRevision: _bindings.playback.rangeRevision,
          );
          if (s.error != null) message(s.error!, kind: FeedbackKind.error);
          recoverySave.observe(s.project, launched: launched);
        });
        if (widget.showDemo) {
          // Waiting for the demo plan moves its completion emission before
          // subscription setup. Preserve the initial recovery observation.
          recoverySave.observe(current.project, launched: launched);
        }
    }
  }

  Future<DoodleProject> demo() =>
      (widget.demoProjectBuilder ?? createDefaultDemoProject)();

  Widget _startupContent(
    BuildContext context,
  ) => BlocBuilder<StartupIntroCubit, StartupIntroState>(
    bloc: intro,
    buildWhen: (before, after) =>
        before.startup != after.startup ||
        before.transitioned != after.transitioned ||
        before.motionDone != after.motionDone,
    builder: (context, opening) {
      if (!opening.transitioned) {
        return Scaffold(
          body: StartupView(
            artwork: startupArtwork,
            motionDone: opening.motionDone,
            preparationReady: opening.ready,
            onMotion: intro.updateMotion,
            error: opening.startup.status == StartupStatus.failed
                ? localize(AppString.startupFailed, {
                    'error': opening.error ?? '',
                  })
                : null,
            onRetry: initialize,
            onBegin: (reduced) =>
                intro.beginPresentation(reduceMotion: reduced),
            onProgress: intro.updateProgress,
            onComplete: intro.completeMotion,
          ),
        );
      }
      if (!startupArtworkReleaseScheduled) {
        startupArtworkReleaseScheduled = true;
        // Images are borrowed by the outgoing painter until this frame ends.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) intro.confirmReadyPresentation();
          unawaited(startupArtwork.dispose());
        });
      }
      return StartupReadyTransition(
        child: _bindings.workspace.editorPresentation(),
      );
    },
  );
}
