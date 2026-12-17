part of 'studio_dialog.dart';

extension _StudioContent on _StudioDialogState {
  Widget _content(BuildContext context, StudioState s) {
    final scene = s.scene;
    return !s.loaded
        ? Center(
            child: s.busy
                ? const AppProgressIndicator()
                : AppButton.primary(
                    onPressed: cubit.load,
                    child: AppText(context.l10n.retryLoadingDrafts),
                  ),
          )
        : switch (_page) {
            0 => _StudioScriptForm(
              state: s,
              script: script,
              brief: brief,
              onChanged: _inputChanged,
              onPlan: _plan,
              controls: StudioDesignControls(
                document: s.document,
                busy: s.busy,
                onChooseFont: _chooseFont,
                onLanguageModeChanged: _setLanguageMode,
                onStyleChanged: _changeStyle,
                onSelectProfile: _selectProfile,
                onClearProfile: () => cubit.setProfile(null),
              ),
            ),
            1 =>
              scene == null
                  ? Center(child: AppText(context.l10n.startScriptPlanScenes))
                  : StudioSceneReview(
                      state: s,
                      scene: scene,
                      cubit: cubit,
                      settings: widget.settings,
                      artworks: widget.artworks,
                      revision: revision,
                      onChoose: _chooseAsset,
                      onRedraw: _redraw,
                    ),
            _ => StudioApprovedLibrary(
              assets: cubit.availableAssets,
              style: s.document.drawingStyle,
              busy: s.busy,
              libraryEmpty: s.library.isEmpty,
              onOpenLibrary: cubit.openLibrary,
              search: librarySearch,
            ),
          };
  }
}
