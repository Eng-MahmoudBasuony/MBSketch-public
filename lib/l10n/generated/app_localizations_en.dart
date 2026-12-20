// Preserve intentional ARB bidi isolation controls in generated translations.
// ignore_for_file: text_direction_code_point_in_literal

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get bringIdeasLifeOneStrokeAtTime =>
      'Bring your ideas to life, one stroke at a time.';

  @override
  String get version => 'Version';

  @override
  String get build => 'Build';

  @override
  String get workspaceVisualStorytelling =>
      'A workspace for visual storytelling';

  @override
  String
  get createWhiteboardAnimationsDrawingsTextScenesAudioPreviewStoryExportItOne =>
      'Create whiteboard animations with drawings, text, scenes and audio. Preview your story and export it from one workspace.';

  @override
  String get exploreReleaseCompleteRecordedHistory =>
      'Explore this release and the complete recorded history.';

  @override
  String get openSourceLicenses => 'Open-source licenses';

  @override
  String get mbsketchLicensedUnderAgpl30SomeBundledAssetsAlsoAppearOpen =>
      'MBSketch is licensed under AGPL-3.0. Some bundled assets also appear in OpenDoodler. See the third-party notices for attribution.';

  @override
  String get builtFlutterSourceNoticesAvailableOpenSourceLicenses =>
      'Built with Flutter. Source notices are available in Open-source licenses.';

  @override
  String get currentRelease => 'Current release';

  @override
  String get releaseArchive => 'Release archive';

  @override
  String
  get recordWhatChangedInstallingOlderVersionRequiresSavedBuildSourceRevision =>
      'A record of what changed. Installing an older version requires its saved build or source revision.';

  @override
  String get installedRelease => 'Installed release';

  @override
  String get viewChanges => 'View changes';

  @override
  String get versionInformationUnavailable =>
      'Version information is unavailable.';

  @override
  String get releaseNotesInstalledBuildUnavailable =>
      'Release notes for the installed build are unavailable.';

  @override
  String get releaseHistoryUnavailable => 'Release history is unavailable.';

  @override
  String get exportSaveDialogAlreadyOpen =>
      'An export save dialog is already open.';

  @override
  String get temporaryExportUnavailableExportAgain =>
      'The temporary export is unavailable. Export again.';

  @override
  String get chooseDestinationOutsideTemporaryExport =>
      'Choose a destination outside the temporary export.';

  @override
  String get couldNotSaveExportChooseAnotherDestinationTryAgain =>
      'Could not save the export. Choose another destination and try again.';

  @override
  String get fileSavingUnavailableTryAgain =>
      'File saving is unavailable. Try again.';

  @override
  String get couldNotCompleteExportTryAgainChooseAnotherFormat =>
      'Could not complete the export. Try again or choose another format.';

  @override
  String get mp4DoesNotPreserveTransparencyChooseProRes4444MovPngFrames =>
      'MP4 does not preserve transparency. Choose ProRes 4444 MOV or PNG frames.';

  @override
  String get transparencyRequiresProRes44444444Xq =>
      'Transparency requires ProRes 4444 or 4444 XQ.';

  @override
  String get savingExport => 'Saving export';

  @override
  String get exportDownloadStarted => 'Export download started';

  @override
  String get temporaryExportFilesCouldNotRemoved =>
      'Temporary export files could not be removed.';

  @override
  String get exportPreferencesCouldNotSaved =>
      'Export preferences could not be saved.';

  @override
  String get invalidLibraryRenameRecoveryData =>
      'Invalid library rename recovery data.';

  @override
  String get enterSixEightHexDigits => 'Enter six or eight HEX digits.';

  @override
  String get couldNotLoadMoreGraphicsTryAgain =>
      'Could not load more graphics. Try again.';

  @override
  String get sceneSettingsChangedReopenDialogReviewLatestValues =>
      'Scene settings changed. Reopen this dialog to review the latest values.';

  @override
  String get savedGenerationSession => 'Saved generation session';

  @override
  String generationStageValue(Object stage) {
    return 'Stage: $stage';
  }

  @override
  String completedImagesReviewPlanningRequests(Object images, Object turns) {
    return 'Completed images: $images. Review and planning requests: $turns.';
  }

  @override
  String get resumeSavedGeneration => 'Resume saved generation';

  @override
  String get startNewGeneration => 'Start a new generation';

  @override
  String diagnosticCode(Object code) {
    return 'Diagnostic code: $code';
  }

  @override
  String get imageGeneration => 'Image generation';

  @override
  String get checkingGeneratedImage => 'Checking the generated image';

  @override
  String get visualReview => 'Visual review';

  @override
  String get repairPlanning => 'Repair planning';

  @override
  String get preparingReviewedImage => 'Preparing the reviewed image';

  @override
  String get savingImageCandidate => 'Saving the image candidate';

  @override
  String get checkingSavingGeneratedImage =>
      'Checking and saving the generated image…';

  @override
  String get savingReviewedImageCandidate =>
      'Saving the reviewed image candidate…';

  @override
  String
  get generationConnectionInterruptedSavedSessionCanContinueLastCompletedStage =>
      'The generation connection was interrupted. The saved session can continue from its last completed stage.';

  @override
  String
  get generationStageTimedOutCompletedImagesReviewsSavedResumeSessionContinue =>
      'The generation stage timed out. Completed images and reviews are saved; resume the session to continue.';

  @override
  String get generationAccountNeedsAttentionSignAgainThenResumeSavedSession =>
      'The generation account needs attention. Sign in again, then resume the saved session.';

  @override
  String get generationAccountLimitReachedResumeSavedSessionAfterLimitResets =>
      'The generation account limit was reached. Resume the saved session after the limit resets.';

  @override
  String
  get aiResponseStillInvalidAfterAutomaticRepairImageCompletedStagesSavedResume =>
      'The AI response is still invalid after automatic repair. The image and completed stages are saved; resume to retry this stage.';

  @override
  String
  get serviceRejectedGenerationRequestCompletedStagesSavedCheckModelRequestBeforeStarting =>
      'The service rejected this generation request. Completed stages are saved. Check the model and request before starting again.';

  @override
  String get imageServiceReturnedUnreadableImageCompletedSessionStagesSaved =>
      'The image service returned an unreadable image. Completed session stages are saved.';

  @override
  String
  get generationSessionCouldNotSavedCheckAvailableStorageAccessThenRetryApproved =>
      'The generation session could not be saved. Check available storage and access, then retry. Approved artwork is unchanged.';

  @override
  String
  get savedGenerationSessionDamagedStartNewGenerationPreserveItSeparatelyRetryApproved =>
      'The saved generation session is damaged. Start a new generation to preserve it separately and retry. Approved artwork is unchanged.';

  @override
  String
  get sceneReferencesAccountModelChangedStartNewGenerationPreviousSessionCannotReplace =>
      'The scene, references, account or model changed. Start a new generation; the previous session cannot replace the changed artwork.';

  @override
  String
  get generationSessionAlreadyActiveAnotherWindowWaitItFinishStopItThere =>
      'This generation session is already active in another window. Wait for it to finish or stop it there.';

  @override
  String
  get savedGenerationSessionReachedRequestLimitCompletedWorkPreservedStartNewGeneration =>
      'The saved generation session reached its request limit. Completed work is preserved; start a new generation explicitly to try again.';

  @override
  String get generationStoppedSavedSessionCanContinueLastCompletedStage =>
      'Generation stopped. The saved session can continue from its last completed stage.';

  @override
  String
  get automaticRepairCouldNotResolveAllVisualDifferencesImagesReviewHistorySaved =>
      'Automatic repair could not resolve all visual differences. The images and review history are saved.';

  @override
  String
  get generationStageFailedUnexpectedlyDiagnosticCodeCompletedSessionStagesSaved =>
      'This generation stage failed unexpectedly. Its diagnostic code and completed session stages are saved.';

  @override
  String
  get independentAnimationCouldNotVerifiedCompletedPreparationSavedRetryContinueApprovedArtwork =>
      'Independent animation could not be verified. Completed preparation is saved; retry to continue. Approved artwork is unchanged.';

  @override
  String get connectorsCannotSeparatedSafelyArtworkOriginalUnchanged =>
      'The connectors cannot be separated safely from this artwork. The original is unchanged.';

  @override
  String get couldNotSeparateArtworkOriginalUnchangedRetryAnalysis =>
      'Could not separate the artwork. The original is unchanged; retry the analysis.';

  @override
  String get selectOneReferenceArtworkSeparateConnectors =>
      'Select one reference artwork to separate its connectors.';

  @override
  String get reviewIndependentElementTiming =>
      'Review independent element timing';

  @override
  String get projectChangedReopenArtworkSeparation =>
      'The project changed. Reopen artwork separation.';

  @override
  String get separateElementsIndependentTiming =>
      'Separate elements for independent timing';

  @override
  String
  get extractEachArrowIntoOwnElementUsingOriginalPixelsReviewBeforeApplying =>
      'Extract each arrow into its own element using the original pixels. Review before applying; Undo restores the original.';

  @override
  String get analyzeElementSeparation => 'Analyze element separation';

  @override
  String get applySeparation => 'Apply separation';

  @override
  String get connectionsAddedAsSeparateEditableElementsWhenPreparingScene =>
      'Connections are added as separate editable elements when preparing the scene.';

  @override
  String get separatingCompleteSubjects => 'Separating complete subjects…';

  @override
  String get reviewingIndependentSourceElements =>
      'Reviewing independent source elements…';

  @override
  String get convertingCompletedElements => 'Converting completed elements…';

  @override
  String get preparingIndependentNativeConnectors =>
      'Preparing independent native connectors…';

  @override
  String get correctingIsolatedSceneDraft =>
      'Correcting the isolated scene draft…';

  @override
  String get reviewingConnectedScene => 'Reviewing the connected scene…';

  @override
  String
  get manualSourceRegionsPreservedIndependentAnimationNeedsReviewedNewArrangementBeforeScene =>
      'Manual source regions are preserved. Independent animation needs a reviewed new arrangement before this scene can be added.';

  @override
  String get defaultLabel => 'Default';

  @override
  String get loadingDefaultStyle => 'Loading default style…';

  @override
  String builtStyleReferences(Object count) {
    return 'Built-in style · $count references';
  }

  @override
  String get customizeCopy => 'Customize a copy';

  @override
  String copyOfName(Object name) {
    return 'Copy of $name';
  }

  @override
  String get couldNotLoadBuiltStyleSavedProfilesStillAvailable =>
      'Could not load the built-in style. Your saved profiles are still available.';

  @override
  String get addReferenceImagesProfileBeforeUsingItImageGeneration =>
      'Add reference images to this profile before using it for image generation.';

  @override
  String
  get aiReferenceProfilesUseImageArtworkChooseSingleReferenceEnableTechnicalTeaching =>
      'AI reference profiles use image artwork. Choose a single reference to enable technical teaching layouts.';

  @override
  String get designProfiles => 'Design profiles';

  @override
  String
  get profilesIncludeFontsDrawingStyleAiReferenceImagesUsingProfileAffectsNext =>
      'Profiles include fonts, drawing style and AI reference images. Using a profile affects the next plan; existing artwork and manual edits stay unchanged.';

  @override
  String get couldNotLoadSaveProfilesSavedCatalogKept =>
      'Could not load or save profiles. Your saved catalog was kept.';

  @override
  String get newProfile => 'New profile';

  @override
  String get saveCurrentDesignAsProfile => 'Save current design as profile';

  @override
  String get editDesignProfile => 'Edit design profile';

  @override
  String get profileName => 'Profile name';

  @override
  String get aiDrawingDirection => 'AI drawing direction';

  @override
  String
  get referenceImagesGuideIllustrationStyleNotSubjectsWordingVectorDrawingPreservesEditable =>
      'Reference images guide illustration style, not subjects or wording. Vector drawing preserves editable paths; texture requires image generation.';

  @override
  String get whatFollowReference => 'What to follow from this reference';

  @override
  String get addAiReferenceImage => 'Add AI reference image';

  @override
  String get couldNotSaveValidateProfileEditsKeptCheckNameImagesStorageThen =>
      'Could not save or validate the profile. Your edits are kept. Check the name, images and storage, then retry.';

  @override
  String get clearNextPlanProfile => 'Clear next-plan profile';

  @override
  String get profileSelectedNextPlanExistingArtworkManualEditsUnchanged =>
      'Profile selected for the next plan. Existing artwork and manual edits are unchanged.';

  @override
  String get aiConnectionCannotSendMultipleReferenceImagesSavedWorkUnchanged =>
      'This AI connection cannot send multiple reference images. Your saved work is unchanged.';

  @override
  String
  get savedPreparationDoesNotMatchCurrentOperationContextItKeptRestoreMatching =>
      'Saved preparation does not match the current operation context. It was kept. Restore the matching input or start a new operation explicitly.';

  @override
  String get restoringPendingPreparationReview =>
      'Restoring pending preparation for review…';

  @override
  String
  get generationStoppedAtOperationBudgetReservedRequestsRemainCountedIncludingCancelledUncertain =>
      'Generation stopped at the operation budget. Reserved requests remain counted, including cancelled or uncertain requests.';

  @override
  String
  get currentScenePlanCannotFinishWithinRemainingOperationBudgetPlanningRequestsAlready =>
      'The current scene plan cannot finish within the remaining operation budget. Planning requests are already counted. No new request was sent at this checkpoint.';

  @override
  String get operationBudgetCouldNotVerifiedNoNewGenerationRequestSent =>
      'The operation budget could not be verified. No new generation request was sent.';

  @override
  String
  get accountModelOperationInputChangedStartNewOperationExplicitlyBeforeContinuingPrevious =>
      'The account, model or operation input changed. Start a new operation explicitly before continuing; previous requests remain counted.';

  @override
  String get operationRequestLimits => 'Operation request limits';

  @override
  String get textVisionRequests => 'Text and vision requests';

  @override
  String get imageRequests => 'Image requests';

  @override
  String get enterValidWholeRequestLimits =>
      'Enter valid whole request limits.';

  @override
  String get startNewOperation => 'Start new operation';

  @override
  String
  get limitsCountGenerationRequestsNotMoneyTokensFailuresCancellationsUncertainResultsRemain =>
      'Limits count generation requests, not money or tokens. Failures, cancellations and uncertain results remain counted. Raising a limit authorizes more requests for this operation.';

  @override
  String operationRequestsTextImages(
    Object text,
    Object textLimit,
    Object images,
    Object imageLimit,
  ) {
    return 'Operation requests: text $text/$textLimit, images $images/$imageLimit';
  }

  @override
  String get newOperationStartsOnNextRequestPreviousReservationsRemainHistory =>
      'A new operation starts on the next request. Previous reservations remain in history.';

  @override
  String
  get planningUsesRequestsTooSceneStructureRequestMinimumUnknownUntilPlanningFinishes =>
      'Planning uses requests too. The scene structure and request minimum are unknown until planning finishes; retries and repairs may need more.';

  @override
  String
  minimumRemainingTextRequestsIfUnknownBoardsNeedIllustrationsKnownImagesRetries(
    Object minimum,
    Object illustrated,
    Object images,
  ) {
    return 'Minimum remaining: $minimum text requests; $illustrated if unknown boards need illustrations. Known images: $images. Retries and repairs are additional.';
  }

  @override
  String
  get technicalScenesAlreadyContainEditableElementsImageBoardsSeparatedConvertedAsNeeded =>
      'Technical scenes already contain editable elements. Image boards are separated and converted as needed. Completed work is reused.';

  @override
  String get selectedCodeFontDoesNotCoverEveryCharacter =>
      'The selected code font does not cover every character.';

  @override
  String
  get newVideosReuseVisualReferenceStudioTechnicalScenesKeepCodeLabelsEditable =>
      'New videos reuse Visual Reference Studio. Technical scenes keep code and labels editable; illustrated scenes use your visual reference. Attached audio controls scene timing.';

  @override
  String get approveTechnicalScene => 'Approve technical scene';

  @override
  String get technicalSceneCodeElementsRemainEditable =>
      'Technical scene — code and elements remain editable.';

  @override
  String get useTechnicalTeachingStylesNewScenes =>
      'Use technical teaching styles for new scenes';

  @override
  String
  get configurationFilesDartCodeDeviceScreensDiagnosticsUseEditableTextExistingApproved =>
      'Configuration files, Dart code, device screens and diagnostics use editable text. Existing approved artwork is kept.';

  @override
  String get eachSceneComposedApprovedIndependentlyThenAddedOrder =>
      'Each scene is composed and approved independently, then added in order.';

  @override
  String get couldNotPrepareReadableTechnicalSceneSavedArtworkUnchanged =>
      'Could not prepare a readable technical scene. Saved artwork is unchanged.';

  @override
  String get nativeTechnicalArtworkNeedsReview =>
      'Native technical artwork needs review.';

  @override
  String get technicalTeachingStylesCurrentlyRequire169Canvas =>
      'Technical teaching styles currently require a 16:9 canvas.';

  @override
  String get technicalLayoutCannotFallBackImageLettering =>
      'Technical layout cannot fall back to image lettering';

  @override
  String get automaticPlanContainsInvalidBoardRoleUseOverviewDetail =>
      'Automatic plan contains an invalid board role. Use overview or detail.';

  @override
  String get automaticPlanNeedsAtLeastOneBoard =>
      'Automatic plan needs at least one board.';

  @override
  String get automaticPlanRepeatsBoardKeyGiveEachDistinctBoardUniqueKey =>
      'Automatic plan repeats a board key. Give each distinct board a unique key.';

  @override
  String get automaticPlanRefersUnknownBoardUseDeclaredBoardKey =>
      'Automatic plan refers to an unknown board. Use a declared board key.';

  @override
  String get automaticPlanContainsUnusedBoardIncludeItNarrationRemoveIt =>
      'Automatic plan contains an unused board. Include it in the narration or remove it.';

  @override
  String
  get automaticPlanHasMultipleOverviewBoardsReuseOneOverviewBoardKeyThroughout =>
      'Automatic plan has multiple overview boards. Reuse one overview board key throughout the lesson.';

  @override
  String get automaticPlanNeedsOneSharedOverviewBoardMultipleDetailTopics =>
      'Automatic plan needs one shared overview board for multiple detail topics.';

  @override
  String get automaticPlanMustBeginOnSharedOverviewBoard =>
      'Automatic plan must begin on the shared overview board.';

  @override
  String
  get automaticPlanSwitchesDetailTopicsWithoutReturningSharedOverviewAssignSpokenTransition =>
      'Automatic plan switches detail topics without returning to the shared overview. Assign a spoken transition to that overview before the next detail board.';

  @override
  String
  get saveOriginalBackupThenRebuildNarrationTimingReplaceOldDrawingsCamerasBetween =>
      'Save an original backup, then rebuild narration timing and replace old drawings and cameras between the first and last chosen recordings. Keep outside scenes and source audio; locked or hidden drawings stay protected.';

  @override
  String get checkingGeneratedArtworkIntegrity =>
      'Checking generated artwork integrity…';

  @override
  String get connectingIllustratedTeachingUnits =>
      'Connecting the illustrated teaching units…';

  @override
  String get reviewingConnectedIllustration =>
      'Reviewing the connected illustration…';

  @override
  String get connectedIllustrationNeedsVisualReviewOriginalProjectKept =>
      'The connected illustration needs a visual review. The original project was kept.';

  @override
  String get invalidAutomaticIllustrationRelationships =>
      'Invalid automatic illustration relationships.';

  @override
  String get artworkPreparationLostVisibleDetailsOriginalProjectKept =>
      'Artwork preparation lost visible details. The original project was kept.';

  @override
  String get invalidArtworkComparison => 'Invalid artwork comparison.';

  @override
  String
  get generatedArtworkCannotAnimatedAsIndependentCompleteElementsOriginalProjectKept =>
      'Generated artwork cannot be animated as independent complete elements. The original project was kept.';

  @override
  String get couldNotCompleteArtworkIntegrityReviewOriginalProjectKept =>
      'Could not complete the artwork integrity review. The original project was kept.';

  @override
  String get refiningCompleteSceneElementsWithoutRedrawing =>
      'Refining complete scene elements without redrawing…';

  @override
  String get reusingReviewedScenePreparation =>
      'Reusing reviewed scene preparation…';

  @override
  String get savingReviewedScenePreparation =>
      'Saving reviewed scene preparation…';

  @override
  String
  get separatedArtworkLostVisibleDetailsApprovedBoardKeptIntactPenDrawingParts =>
      'Separated artwork lost visible details. The approved board was kept intact for pen drawing; its parts are not individually animated.';

  @override
  String
  get chooseNarrationScenesTimelineOrderRegularCreationKeepsExistingTimingDirectAudio =>
      'Choose narration scenes in timeline order. Regular creation keeps existing timing. Direct from audio saves an original backup and replaces the range from the first to last chosen recording, including silent drawings and cameras between them. Scenes outside that range are preserved.';

  @override
  String
  get projectAudioSelectedDirectAudioBacksUpOriginalRebuildsRangeBetweenChosen =>
      'Project audio selected. Direct from audio backs up the original and rebuilds the range between chosen recordings, replacing silent drawings and cameras inside it. Regular creation keeps existing scene timing.';

  @override
  String get directAudio => 'Direct from audio';

  @override
  String
  get automaticDirectionCouldNotRouteEveryRequiredArrowSafelyBetweenSceneElements =>
      'Automatic direction could not route every required arrow safely between scene elements. The original project and manual edits were kept.';

  @override
  String get connectorHasNoSafeRouteAroundArtworkChangeNotApplied =>
      'The connector has no safe route around the artwork. The change was not applied.';

  @override
  String
  get automaticDirectionStoppedBeforeRebuildingProjectOriginalProjectKept =>
      'Automatic direction stopped before rebuilding the project. The original project was kept.';

  @override
  String get keepAutomaticVisualDirectionWithin2000Characters =>
      'Keep automatic visual direction within 2000 characters.';

  @override
  String
  get automaticallyDirectSelectedAudioBackUpOriginalRebuildSceneTimingConnectedReference =>
      'Automatically direct the selected audio: back up the original, rebuild scene timing and connected reference-style boards, preserve the original voice and review the result.';

  @override
  String
  get rebuildChosenNarrationScenesTheirTimingAfterSavingOriginalBackupKeepSource =>
      'Rebuild the chosen narration scenes and their timing after saving an original backup. Keep source audio; remove old placement gaps. Locked or hidden artwork stays protected.';

  @override
  String
  get automaticDirectionNeedsAudioStyleReferenceOriginalProjectBackupSupport =>
      'Automatic direction needs audio, a style reference and original-project backup support.';

  @override
  String get attachNarrationBeforeAutomaticDirection =>
      'Attach narration before automatic direction.';

  @override
  String
  get automaticDirectionCannotReplaceUnselectedAudioSelectNarrationScenesRangeChooseSmaller =>
      'Automatic direction cannot replace unselected audio. Select the narration scenes in this range or choose a smaller range.';

  @override
  String get savingOriginalProjectBeforeAutomaticDirection =>
      'Saving the original project before automatic direction…';

  @override
  String get planningConnectedScenesRecording =>
      'Planning connected scenes from the recording…';

  @override
  String get invalidAutomaticDirectionPlan =>
      'Invalid automatic direction plan.';

  @override
  String get invalidTranscriptCorrection => 'Invalid transcript correction.';

  @override
  String
  get newVideosUseVisualReferenceStudioComposeCompleteScenesSeparateElementsSynchronize =>
      'New videos use Visual Reference Studio to compose complete scenes, separate elements and synchronize attached audio. Lettering inside generated artwork is part of the drawing. Existing element revisions preserve native text.';

  @override
  String get planningVisualScenesNarration =>
      'Planning visual scenes from narration…';

  @override
  String get generatingCompleteVisualScenes =>
      'Generating complete visual scenes…';

  @override
  String get separatingVisualSceneElements =>
      'Separating visual scene elements…';

  @override
  String get preparingVisualSceneElements => 'Preparing visual scene elements…';

  @override
  String get visualSceneProductionUnavailableNoArtworkChanged =>
      'Visual scene production is unavailable. No artwork was changed.';

  @override
  String get visualScenePreparationNeedsReview =>
      'Visual scene preparation needs review.';

  @override
  String
  get referenceTextureAppliedIndividualIllustrationsTextStaysEditableImagesRetainElementEntrance =>
      'Reference texture is applied to individual illustrations. Text stays editable. Images retain the element entrance settings; request vector artwork if you prefer pen strokes.';

  @override
  String get generatingReferenceStyleArtworkMayTakeSeveralMinutesYouCanStop =>
      'Generating reference-style artwork. This may take several minutes; you can stop.';

  @override
  String
  get automaticVisualReviewStoppedAtLimitCompletedEditsRemainUndoableReviewPreview =>
      'Automatic visual review stopped at its limit. Completed edits remain undoable. Review the preview and send a specific follow-up for remaining issues.';

  @override
  String
  get directorResponseTimedOutCompletedEditsRemainUndoableRetrySpecificRequestDo =>
      'The director response timed out. Completed edits remain undoable. Retry with a specific request; do not recreate completed scenes.';

  @override
  String get reviewingDrawingAgainstEveryDesignReference =>
      'Reviewing the drawing against every design reference…';

  @override
  String get correctingDrawingAutomaticallyUsingVisualReview =>
      'Correcting the drawing automatically using the visual review…';

  @override
  String get replanningDrawingAutomaticallyResolveRepeatedVisualDifferences =>
      'Replanning the drawing automatically to resolve repeated visual differences…';

  @override
  String
  get automaticCorrectionReplanningCouldNotResolveRemainingVisualDifferencesSavedArtworkUnchanged =>
      'Automatic correction and replanning could not resolve the remaining visual differences. Saved artwork is unchanged.';

  @override
  String get generationStoppedSavedArtworkUnchanged =>
      'Generation stopped. Saved artwork is unchanged.';

  @override
  String
  get imageStillDiffersDesignReferencesAfterVisualReviewSavedArtworkUnchangedRefine =>
      'The image still differs from the design references after visual review. Saved artwork is unchanged. Refine the profile or scene brief and retry.';

  @override
  String
  get visualReviewDesignReferencesUnavailableSavedArtworkUnchangedUseConnectionSupportsMultiple =>
      'Visual review of the design references is unavailable. Saved artwork is unchanged. Use a connection that supports multiple images.';

  @override
  String
  get referenceStyleImageGenerationUnavailableNoArtworkChangedChooseVectorArtworkExplicitly =>
      'Reference-style image generation is unavailable. No artwork was changed. Choose vector artwork explicitly or retry with image generation available.';

  @override
  String
  get artworkGenerationTimedOutNoCandidateArtworkCommittedRetryStopRequest =>
      'Artwork generation timed out. No candidate artwork was committed. Retry or stop the request.';

  @override
  String get attachImage => 'Attach image';

  @override
  String get editScope => 'Edit scope';

  @override
  String get elementsNamedShownRequest =>
      'Elements named or shown in your request';

  @override
  String get selectedElementsOnly => 'Selected elements only';

  @override
  String get currentScene => 'Current scene';

  @override
  String get targetScreenshot => 'Target screenshot';

  @override
  String get styleReference => 'Style reference';

  @override
  String get attachTargetScreenshot => 'Attach target screenshot';

  @override
  String get attachStyleReference => 'Attach style reference';

  @override
  String get preparingReferenceImage => 'Preparing reference image…';

  @override
  String get revisingRequestedArtwork => 'Revising the requested artwork…';

  @override
  String get couldNotAttachImageUsePngJpegUp10MbVisualModel =>
      'Could not attach the image. Use a PNG or JPEG up to 10 MB with a visual model.';

  @override
  String get projectCanvasChangedReopenVideoDirector =>
      'The project or canvas changed. Reopen the video director.';

  @override
  String get downloadSpeechModel574Mb => 'Download speech model (574 MB)';

  @override
  String get downloadingSpeechModel => 'Downloading the speech model…';

  @override
  String get reconnect => 'Reconnect';

  @override
  String get send => 'Send';

  @override
  String get stopping => 'Stopping…';

  @override
  String get videoPreview => 'Video preview';

  @override
  String get discuss => 'Discuss';

  @override
  String get createEdit => 'Create and edit';

  @override
  String get revisingSelectedDrawing => 'Revising the selected drawing…';

  @override
  String get videoDirector => 'Video director';

  @override
  String get thinkingAboutVideo => 'Thinking about your video…';

  @override
  String get planningCompleteScenes => 'Planning complete scenes…';

  @override
  String get generatingSceneDrawings => 'Generating scene drawings…';

  @override
  String get synchronizingDrawingsRecording =>
      'Synchronizing drawings with the recording…';

  @override
  String get applyingSceneEdits => 'Applying scene edits…';

  @override
  String get renderingReviewFrame => 'Rendering a review frame…';

  @override
  String get savingProject => 'Saving the project…';

  @override
  String get chooseExportSettingsDestination =>
      'Choose export settings and destination';

  @override
  String get reviewingResult => 'Reviewing the result…';

  @override
  String get couldNotRestoreDirectorConversation =>
      'Could not restore the director conversation.';

  @override
  String get enterRequestScriptWithinAllowedLength =>
      'Enter a request or script within the allowed length.';

  @override
  String get directorReachedStepLimitReviewProjectContinueConversation =>
      'The director reached the step limit. Review the project and continue the conversation.';

  @override
  String get projectChangedSendRequestAgainUseCurrentProject =>
      'The project changed. Send your request again to use the current project.';

  @override
  String get directorReturnedInvalidOperationCompletedEditsRemainUndoable =>
      'The director returned an invalid operation. Completed edits remain undoable.';

  @override
  String get couldNotCompleteDirectorRequestCompletedEditsRemainUndoable =>
      'Could not complete the director request. Completed edits remain undoable.';

  @override
  String get transcribingRecording => 'Transcribing the recording…';

  @override
  String get couldNotAnalyzeRecordingCheckSpeechModelAudioFile =>
      'Could not analyze the recording. Check the speech model and audio file.';

  @override
  String
  get describeVideoPasteScriptAttachRecordingDiscussDirectionAskDirectorCreateIt =>
      'Describe your video, paste a script, or attach a recording. Discuss the direction and ask the director to create it. Changes can be undone in the editor.';

  @override
  String get you => 'You';

  @override
  String get reviewTranscriptBeforeCreatingScenes =>
      'Review the transcript before creating scenes.';

  @override
  String get removeRecording => 'Remove recording';

  @override
  String get messageVideoScript => 'Message or video script';

  @override
  String get attachRecording => 'Attach recording';

  @override
  String get useProjectAudio => 'Use project audio';

  @override
  String get projectNarration => 'Project narration';

  @override
  String get readingProjectNarration => 'Reading project narration…';

  @override
  String get transcribingProjectNarration => 'Transcribing project narration…';

  @override
  String
  get chooseNarrationScenesTimelineOrderCreatingVideoReplacesTheirDrawingsOneUndo =>
      'Choose narration scenes in timeline order. Creating the video replaces their drawings in one Undo step; audio, cameras and scene timing stay unchanged. Unselected scenes are preserved.';

  @override
  String get noAudibleNarrationFoundProjectAddAudioSceneFirst =>
      'No audible narration was found in the project. Add audio to a scene first.';

  @override
  String get useSelectedAudio => 'Use selected audio';

  @override
  String
  get projectAudioSelectedCreatingReplacesDrawingsChosenScenesAudioTimelineStayUnchanged =>
      'Project audio selected. Creating replaces drawings in the chosen scenes; audio and timeline stay unchanged.';

  @override
  String get projectAudioChangedChooseProjectAudioAgain =>
      'Project audio changed. Choose the project audio again.';

  @override
  String get couldNotAnalyzeProjectNarrationCheckSelectedClipsSpeechModel =>
      'Could not analyze project narration. Check the selected clips and speech model.';

  @override
  String get chooseAtLeastOneNarrationScene =>
      'Choose at least one narration scene.';

  @override
  String get projectNarrationNeedsValidTranscript =>
      'Project narration needs a valid transcript.';

  @override
  String
  get selectedScenesContainLockedHiddenDrawingsUnlockShowThemBeforeReplacingDrawings =>
      'Selected scenes contain locked or hidden drawings. Unlock or show them before replacing the drawings.';

  @override
  String get generatedDrawingsWouldChangeProjectTimingNoScenesWereChanged =>
      'Generated drawings would change the project timing. No scenes were changed.';

  @override
  String
  get projectNarrationNeedsOneCompleteBoardPerSelectedSceneNoScenesWere =>
      'Project narration needs one complete board per selected scene. No scenes were changed.';

  @override
  String
  get attachStyleReferenceBeforeGeneratingProjectScenesReferenceImageMode =>
      'Attach a style reference before generating project scenes in reference-image mode.';

  @override
  String get penTipX => 'Pen tip X (%)';

  @override
  String get penTipY => 'Pen tip Y (%)';

  @override
  String get enterPercentage0100 => 'Enter a percentage from 0 to 100.';

  @override
  String get adjustImportedHand => 'Adjust imported hand';

  @override
  String get clickPenTipImageAlignItDrawing =>
      'Click the pen tip in the image to align it with the drawing.';

  @override
  String get penTipAlignment => 'Pen tip alignment';

  @override
  String get importedHandSize => 'Imported hand size';

  @override
  String get resetHandAlignment => 'Reset hand alignment';

  @override
  String get drawingHand => 'Drawing & hand';

  @override
  String get importCustomHandPng => 'Import custom hand PNG';

  @override
  String get couldNotImportDrawingHandChooseValidPngImage =>
      'Could not import the drawing hand. Choose a valid PNG image.';

  @override
  String get drawingSettingsChangedReopenDialog =>
      'Drawing settings changed. Reopen this dialog.';

  @override
  String get videoToolsMissingBuildUseCompleteMacOsApplication =>
      'Video tools are missing from this build. Use the complete macOS application.';

  @override
  String get savePortableCopy => 'Save portable copy';

  @override
  String get openVideoDocumentPortableFolder =>
      'Open video document or portable folder';

  @override
  String get videoPackage => 'Video package';

  @override
  String
  get copiesVideoDrawingsAudioIntoOneMovableFolderOriginalSaveLocationStays =>
      'Copies the video, drawings and audio into one movable folder. Your original save location stays unchanged.';

  @override
  String get folderName => 'Folder name';

  @override
  String get useShortFolderNameWithoutSlashesReservedCharacters =>
      'Use a short folder name without slashes or reserved characters.';

  @override
  String get cancellingCopy => 'Cancelling copy…';

  @override
  String get copyCouldNotSavedChooseAnotherFolderNameExistingFilesUnchanged =>
      'The copy could not be saved. Choose another folder or name; existing files are unchanged.';

  @override
  String get copyCancelled => 'Copy cancelled.';

  @override
  String get portableCopySavedOpenFolderResumeOnAnotherLocation =>
      'Portable copy saved. Open its folder to resume on another location.';

  @override
  String get chooseFolderSaveCopy => 'Choose folder and save copy';

  @override
  String get addLibraryAnnotation => 'Add a library annotation';

  @override
  String get addAnnotation => 'Add annotation';

  @override
  String get chooseAnotherGraphic => 'Choose another graphic';

  @override
  String get drawBoxWhereAnnotationShouldAppearProportionsPreserved =>
      'Draw a box where this annotation should appear. Its proportions are preserved.';

  @override
  String get videoChangedReopenLibraryInsertion =>
      'The video changed. Reopen library insertion.';

  @override
  String get libraryArtworkCouldNotPrepared =>
      'Library artwork could not be prepared.';

  @override
  String get videoAudio => 'Video audio';

  @override
  String get drawingSoundClipsCannotOverlap =>
      'Drawing sound clips cannot overlap.';

  @override
  String get playOnlyWhilePenDraws => 'Play only while the pen draws';

  @override
  String get silencesClipAfterDrawingCompletesWhenTrackingLost =>
      'Silences this clip after drawing completes or when tracking is lost.';

  @override
  String get originalVideoAudio => 'Original video audio';

  @override
  String get videoHasNoOriginalAudio => 'This video has no original audio.';

  @override
  String get addAudio => 'Add audio';

  @override
  String get audioPositionSeconds => 'Audio position (seconds)';

  @override
  String get audioPositionMustWithinVideo =>
      'Audio position must be within the video.';

  @override
  String get audioExtendsBeyondSourceVideo =>
      'Audio extends beyond the source video.';

  @override
  String get videoAudioChangedReopenAudioEditing =>
      'The video or audio changed. Reopen audio editing.';

  @override
  String get correctTargetOnFrame => 'Correct target on this frame';

  @override
  String get drawBoxAroundSameTargetOnPausedFrameOnlyFrameCorrectedReanalyse =>
      'Draw a box around the same target on the paused frame. Only this frame is corrected; reanalyse from here to update the following interval.';

  @override
  String get videoAnnotation => 'Video annotation';

  @override
  String get importVideoPauseOnTargetThenDrawReviewTracking =>
      'Import a video, pause on a target, then draw and review tracking.';

  @override
  String get chooseVideoFile => 'Choose a video file.';

  @override
  String get checkingVideoFramesSourceIdentity =>
      'Checking video frames and source identity…';

  @override
  String get closeWorkspaceRetryImportingVideo =>
      'Close this workspace and retry importing the video.';

  @override
  String get importVideo => 'Import video';

  @override
  String get endS => 'End (s)';

  @override
  String get onlyIntervalAnalysedManualCorrectionsOtherIntervalsPreserved =>
      'Only this interval is analysed. Manual corrections and other intervals are preserved.';

  @override
  String validTrackingFrames(Object valid, Object total) {
    return 'Valid tracking frames: $valid / $total';
  }

  @override
  String get trackingCouldNotPreparedCheckSelectedIntervalRetry =>
      'Tracking could not be prepared. Check the selected interval and retry.';

  @override
  String get targetVideoChangedReopenTrackingReview =>
      'The target or video changed. Reopen tracking review.';

  @override
  String get analyseInterval => 'Analyse interval';

  @override
  String get selectTrackingTarget => 'Select tracking target';

  @override
  String get drawBoxAroundTargetSetContentAreaExcludeFixedToolbars =>
      'Draw a box around the target. Set the content area to exclude fixed toolbars.';

  @override
  String get trackingTarget => 'Tracking target';

  @override
  String get contentArea => 'Content area';

  @override
  String get pauseOnSelectedFrameContinue =>
      'Pause on the selected frame to continue.';

  @override
  String get selectLargerTargetArea => 'Select a larger target area.';

  @override
  String get contentAreaMustContainTarget =>
      'The content area must contain the target.';

  @override
  String get reviewTracking => 'Review tracking';

  @override
  String get reviewSavedTracking => 'Review saved tracking';

  @override
  String get annotationTiming => 'Annotation timing';

  @override
  String get annotationProperties => 'Annotation properties';

  @override
  String get annotationPositionSize => 'Annotation position and size';

  @override
  String get deleteAnnotation => 'Delete annotation';

  @override
  String get enterPositiveSize => 'Enter a positive size.';

  @override
  String get positionMeasuredSourceVideoPixels =>
      'Position is measured in source video pixels.';

  @override
  String get positionMeasuredTrackingTargetAnchorItFollowsSavedTrackingPath =>
      'Position is measured in the tracking target anchor. It follows the saved tracking path.';

  @override
  String get drawingDurationS => 'Drawing duration (s)';

  @override
  String get enterNonNegativeDuration => 'Enter a non-negative duration.';

  @override
  String get enterPositiveDrawingDuration =>
      'Enter a positive drawing duration.';

  @override
  String get annotationVideoChangedReopenProperties =>
      'The annotation or video changed. Reopen its properties.';

  @override
  String get timingChangesAppliedTogetherCancelKeepsDocumentUnchanged =>
      'Timing changes are applied together. Cancel keeps the document unchanged.';

  @override
  String get videoCouldNotPrepared => 'Video could not be prepared.';

  @override
  String get pauseVideoSuccessfullyBeforeEditingAudio =>
      'Pause the video successfully before editing audio.';

  @override
  String get pauseVideoSuccessfullyBeforeExporting =>
      'Pause the video successfully before exporting.';

  @override
  String get exportMp4 => 'Export MP4';

  @override
  String get cancellingExport => 'Cancelling export…';

  @override
  String get videoSaved => 'Video saved.';

  @override
  String get exportCancelled => 'Export cancelled.';

  @override
  String get videoExportCouldNotCompleted =>
      'Video export could not be completed.';

  @override
  String get videoSavedButTemporaryResourcesCouldNotReleased =>
      'The video was saved, but temporary resources could not be released.';

  @override
  String get reviewAnnotationTimingConflictsBeforeExporting =>
      'Review annotation timing conflicts before exporting.';

  @override
  String get previousVideoFrame => 'Previous video frame';

  @override
  String get nextVideoFrame => 'Next video frame';

  @override
  String get videoPosition => 'Video position';

  @override
  String get afterDrawing => 'After drawing';

  @override
  String exitSS(Object start, Object end) {
    return 'Exit ${start}s → ${end}s';
  }

  @override
  String get elementBehavior => 'Element behavior';

  @override
  String get keepVisible => 'Keep visible';

  @override
  String get disappearAfterDrawing => 'Disappear after drawing';

  @override
  String get keepVisibleAfterDrawingS => 'Keep visible after drawing (s)';

  @override
  String get exitAnimation => 'Exit animation';

  @override
  String get fadeOut => 'Fade out';

  @override
  String get shrinkOut => 'Shrink out';

  @override
  String get slideOut => 'Slide out';

  @override
  String get exitDirection => 'Exit direction';

  @override
  String get left => 'Left';

  @override
  String get right => 'Right';

  @override
  String get up => 'Up';

  @override
  String get down => 'Down';

  @override
  String get exitDurationS => 'Exit duration (s)';

  @override
  String
  get exitStartsAfterDrawingCompletesChosenHoldSceneAudioTimingStayUnchanged =>
      'Exit starts after drawing completes and the chosen hold. Scene and audio timing stay unchanged.';

  @override
  String get holdMust03600SecondsExitDurationMust010Seconds =>
      'Hold must be 0–3600 seconds; exit duration must be 0–10 seconds.';

  @override
  String get preparingPreview => 'Preparing preview…';

  @override
  String get previewExit => 'Preview exit';

  @override
  String get previewCouldNotPreparedRetryReopenDraft =>
      'Preview could not be prepared. Retry or reopen this draft.';

  @override
  String get sceneChangedReopenDraftBeforeApplying =>
      'The scene changed. Reopen this draft before applying.';

  @override
  String previewTimeS(Object time) {
    return 'Preview time ${time}s';
  }

  @override
  String get exitExceedsSceneEndIncreaseSceneHoldShortenBehaviorSeeFullExit =>
      'Exit exceeds the scene end. Increase scene hold or shorten this behavior to see the full exit.';

  @override
  String get appliesSelectedUnlockedElementsCancelLeavesProjectUnchanged =>
      'Applies to selected unlocked elements. Cancel leaves the project unchanged.';

  @override
  String drawSWaitS(Object duration, Object delay) {
    return 'Draw ${duration}s · wait ${delay}s';
  }

  @override
  String get enlargeElement => 'Enlarge element';

  @override
  String get showOnBoard => 'Show on board';

  @override
  String get selectElementInspect => 'Select an element to inspect.';

  @override
  String get batchEdit => 'Batch edit';

  @override
  String get elementProperties => 'Element properties';

  @override
  String get inspectOneElement => 'Inspect one element';

  @override
  String get entireSelection => 'Entire selection';

  @override
  String get timing => 'Timing';

  @override
  String get position => 'Position';

  @override
  String get previewElementDrawing => 'Preview element drawing';

  @override
  String get artworkKeepsOriginalAppearance =>
      'This artwork keeps its original appearance.';

  @override
  String startsAt(Object time) {
    return 'Starts at $time';
  }

  @override
  String get mixedValues => 'Mixed values';

  @override
  String get inspectOneElementEditAppearance =>
      'Inspect one element to edit its appearance.';

  @override
  String get addOffset => 'Add offset';

  @override
  String get setValue => 'Set value';

  @override
  String get adjustment => 'Adjustment';

  @override
  String get enterFiniteNumber => 'Enter a finite number.';

  @override
  String get enterValidDrawingPosition => 'Enter a valid drawing position.';

  @override
  String get moreLayerActions => 'More layer actions';

  @override
  String get applySelection => 'Apply to selection';

  @override
  String get onlySelectedElementsChange => 'Only selected elements change.';

  @override
  String get chooseDestination => 'Choose a destination.';

  @override
  String moveElements(Object count) {
    return 'Move $count elements';
  }

  @override
  String get chooseDestinationInternalOrderPreserved =>
      'Choose a destination. Internal order is preserved.';

  @override
  String get relativeElement => 'Relative to an element';

  @override
  String get positionOrder => 'Position in order';

  @override
  String get referenceElement => 'Reference element';

  @override
  String get searchByNameThumbnail => 'Search by name or thumbnail…';

  @override
  String get newPosition => 'New position';

  @override
  String get drawBeforeElement => 'Draw before element';

  @override
  String get drawAfterElement => 'Draw after element';

  @override
  String get drawingPosition => 'Drawing position';

  @override
  String get drawFirst => 'Draw first';

  @override
  String get drawLast => 'Draw last';

  @override
  String get drawingOrderPreview => 'Drawing order preview';

  @override
  String get reorderingChangesDrawingTimingOverlap =>
      'Reordering changes drawing timing and overlap.';

  @override
  String get applyMove => 'Apply move';

  @override
  String get filterLayers => 'Filter layers';

  @override
  String get allLayers => 'All layers';

  @override
  String get selectedLayersOnly => 'Selected layers only';

  @override
  String get searchElements => 'Search elements…';

  @override
  String get topLayersDrawLast => 'Top layers draw last.';

  @override
  String get clearFiltersDragLayers => 'Clear filters to drag layers.';

  @override
  String get moveSelection => 'Move selection';

  @override
  String get videoFormat => 'Video format';

  @override
  String get size => 'Size';

  @override
  String get editingAudio => 'Editing & audio';

  @override
  String get setUpVideoBoardAppearanceBeforeExport =>
      'Set up your video and board appearance before export.';

  @override
  String get videoBoard => 'Video and board';

  @override
  String get drawingPen => 'Drawing and pen';

  @override
  String get watermark => 'Watermark';

  @override
  String get projectName => 'Project name';

  @override
  String get boardPreview => 'Board preview';

  @override
  String get boardBackground => 'Board background';

  @override
  String get changesAppearHereBeforeApplying =>
      'Changes appear here before applying.';

  @override
  String get resolution => 'Resolution';

  @override
  String get frames => 'Frames';

  @override
  String get background => 'Background';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get restoreDefaults => 'Restore defaults';

  @override
  String get landscape => 'Landscape';

  @override
  String get portrait => 'Portrait';

  @override
  String get customSize => 'Custom size';

  @override
  String get viewAll => 'View all';

  @override
  String get paper => 'Paper';

  @override
  String get frameRate => 'Frame rate';

  @override
  String get resolutionChangesKeepDrawingCoordinates =>
      'Resolution changes keep drawing coordinates.';

  @override
  String get projectSettingsChangedReopenDialogReviewLatestValues =>
      'Project settings changed. Reopen this dialog to review the latest values.';

  @override
  String get evenDimensions648192Max335Mp =>
      'Even dimensions: 64–8192; max 33.5 MP';

  @override
  String get useHhMmSsFfWithinSelectedRate =>
      'Use HH:MM:SS:FF within the selected rate';

  @override
  String get chooseProRes44444444XqTransparency =>
      'Choose ProRes 4444 or 4444 XQ for transparency.';

  @override
  String get movCodec => 'MOV codec';

  @override
  String get audioChannels => 'Audio channels';

  @override
  String get audioSampleRate => 'Audio sample rate';

  @override
  String get mono => 'Mono';

  @override
  String get stereo => 'Stereo';

  @override
  String get startingTimecodeNdfMov => 'Starting timecode · NDF · MOV';

  @override
  String get movRec709SdrMp4H264ProResDoesNotAdd =>
      'MOV: Rec.709 SDR · MP4: H.264. ProRes does not add HDR or source bit depth.';

  @override
  String
  get progressiveSquarePixelsInterlacedAnamorphicHdr360StereoscopicProjectsNotSupported =>
      'Progressive, square pixels. Interlaced, anamorphic, HDR, 360° and stereoscopic projects are not supported.';

  @override
  String get keepNarrationAtConsistentListeningLevelAcrossScenes =>
      'Keep narration at a consistent listening level across scenes.';

  @override
  String get chooseRecordings => 'Choose recordings';

  @override
  String selected(Object count, Object total) {
    return 'Selected: $count of $total';
  }

  @override
  String get chooseListeningLevel => 'Choose the listening level';

  @override
  String get useTargetLevelMatchRecordingAlreadySoundsRight =>
      'Use a target level, or match a recording that already sounds right.';

  @override
  String get matchNarration => 'Match narration to';

  @override
  String get setTargetLevel => 'Set a target level';

  @override
  String
  get lufsMeasuresListeningLoudnessMoreNegativeValuesQuieter16StartingTarget =>
      'LUFS measures listening loudness. More negative values are quieter; -16 is the starting target.';

  @override
  String get referenceRecordingSetsLevelItOnlyChangedIfSelected =>
      'The reference recording sets the level. It is only changed if selected.';

  @override
  String get listenReview => 'Listen and review';

  @override
  String get afterMeasuringCompareOriginalPreparedAudioRecordingList =>
      'After measuring, compare the original and prepared audio in the recording list.';

  @override
  String preparedChangesKeptUnchanged(Object changed, Object unchanged) {
    return 'Prepared changes: $changed · Kept unchanged: $unchanged';
  }

  @override
  String get whatChangesWhatStays => 'What changes and what stays?';

  @override
  String get onlySelectedNarrationLeveledMusicPencilAudioTimingTrimsPreserved =>
      'Only selected narration is leveled. Music, pencil audio, timing and trims are preserved.';

  @override
  String get preparingAudioYouCanCancelWithoutChangingProject =>
      'Preparing audio. You can cancel without changing the project.';

  @override
  String get selectAtLeastOneRecordingContinue =>
      'Select at least one recording to continue.';

  @override
  String get measureSelectedRecordingsPreviewChanges =>
      'Measure the selected recordings to preview the changes.';

  @override
  String get listenComparisonThenConfirmReviewApply =>
      'Listen to the comparison, then confirm your review to apply.';

  @override
  String get readyApplyYouCanUndoAllChangesOneStep =>
      'Ready to apply. You can undo all changes in one step.';

  @override
  String get noMeasurableLoudnessRecordingRetained =>
      'No measurable loudness; recording retained.';

  @override
  String get matchAddedNarrationTargetLevelReferenceRecording =>
      'Match added narration to a target level or a reference recording.';

  @override
  String get unifyNarrationLoudness => 'Unify narration loudness';

  @override
  String
  get selectNarrationAcrossScenesChooseTargetReferenceThenReviewBeforeApplyingMusic =>
      'Select narration across scenes, choose a target or reference, then review before applying. Music and pencil audio are unchanged.';

  @override
  String get loudnessReference => 'Loudness reference';

  @override
  String get customTarget => 'Custom target';

  @override
  String get targetLoudnessLufs => 'Target loudness (LUFS)';

  @override
  String get chooseTargetBetween3010Lufs =>
      'Choose a target between -30 and -10 LUFS.';

  @override
  String get selectAllNarrationClips => 'Select all narration clips';

  @override
  String get projectHasNoNarrationClips =>
      'This project has no narration clips.';

  @override
  String get silentMutedRecordingRetained =>
      'Silent or muted recording retained.';

  @override
  String get targetNotReachedSafely => 'Target not reached safely.';

  @override
  String get leveledAudioPrepared => 'Leveled audio prepared.';

  @override
  String get alreadyAtTargetUnchanged => 'Already at target; unchanged.';

  @override
  String get listenBefore => 'Listen before';

  @override
  String get listenAfter => 'Listen after';

  @override
  String get measurePrepareLoudness => 'Measure and prepare loudness';

  @override
  String
  get originalRecordingsPreservedLosslessPreparedAudioIncreasesProjectSizeClipsWithin0 =>
      'Original recordings are preserved. Lossless prepared audio increases project size. Clips within 0.5 LU of the target remain unchanged when their peaks are safe.';

  @override
  String get iReviewedSelectedAudioLevels =>
      'I reviewed the selected audio levels.';

  @override
  String get projectChangedReopenLoudnessLeveling =>
      'The project changed. Reopen loudness leveling.';

  @override
  String get invalidLoudnessDraft => 'Invalid loudness draft.';

  @override
  String get unableProcessRecording => 'Unable to process recording.';

  @override
  String get unableMeasureRecordingLoudness =>
      'Unable to measure recording loudness.';

  @override
  String get chooseAudibleReferenceBetween3010Lufs =>
      'Choose an audible reference between -30 and -10 LUFS.';

  @override
  String get selectedAudioExceedsLosslessLevelingLimit =>
      'Selected audio exceeds the lossless leveling limit.';

  @override
  String get recordingTooLargeLosslessLeveling =>
      'Recording is too large for lossless leveling.';

  @override
  String get someRecordingsCouldNotReachTargetSafelyReviewDeselectThem =>
      'Some recordings could not reach the target safely. Review or deselect them.';

  @override
  String get loudnessProcessingUnavailableOnPlatform =>
      'Loudness processing is unavailable on this platform.';

  @override
  String get penRefinementUnavailableReviewProposedAccents =>
      'Pen refinement was unavailable; review the proposed accents.';

  @override
  String get shortPointer => 'Short pointer';

  @override
  String get saferPenShapeChosenAvoidNearbyArtwork =>
      'A safer pen shape was chosen to avoid nearby artwork.';

  @override
  String newPenAccentsExistingMarksRetainedHandAppearsDuringDrawingUsingProject(
    Object count,
  ) {
    return 'New pen accents: $count. Existing marks are retained. The hand appears during drawing, using Project Settings.';
  }

  @override
  String get lockedElementMustKeepTimingAppearance =>
      'A locked element must keep its timing and appearance.';

  @override
  String get localSpeechAnalysisRequiresMacAppleSilicon =>
      'Local speech analysis requires a Mac with Apple Silicon.';

  @override
  String get invalidSynchronizationInput => 'Invalid synchronization input.';

  @override
  String get invalidSpeechEngine => 'Invalid speech engine.';

  @override
  String get optionalEmphasisOmittedBecauseItOverlapsArtwork =>
      'Optional emphasis omitted because it overlaps artwork.';

  @override
  String get synchronizeSceneNarration => 'Synchronize scene with narration';

  @override
  String get analyzeNarrationPrepareEditablePreview =>
      'Analyze narration to prepare an editable preview.';

  @override
  String
  get narrationAnalyzedLocallySceneArtworkTextSentExistingScriptStudioConnectionSemantic =>
      'Narration is analyzed locally. Scene artwork and text are sent to the existing Script Studio connection for semantic linking.';

  @override
  String get addNarration => 'Add narration';

  @override
  String get importScript => 'Import script';

  @override
  String get narrationScriptOptional => 'Narration script (optional)';

  @override
  String get recordingTimingAuthority =>
      'The recording is the timing authority.';

  @override
  String get speechLanguage => 'Speech language';

  @override
  String get detectAutomatically => 'Detect automatically';

  @override
  String get allowReviewedSemanticDrawingOrder =>
      'Allow reviewed semantic drawing order';

  @override
  String get drawingOrderAlsoChangesLayerCompositingReviewOverlappingArtwork =>
      'Drawing order also changes layer compositing. Review overlapping artwork.';

  @override
  String get pinAllExistingElementTimings => 'Pin all existing element timings';

  @override
  String get downloadLocalSpeechModel547Mb =>
      'Download local speech model (547 MB)';

  @override
  String get analyzeSynchronize => 'Analyze and synchronize';

  @override
  String get cancelAnalysis => 'Cancel analysis';

  @override
  String get recognizedSpeechTiming => 'Recognized speech and timing';

  @override
  String
  get selectElementsResynchronizeOnlyPartEditedValuesPinnedAutomatically =>
      'Select elements to resynchronize only that part. Edited values are pinned automatically.';

  @override
  String get resynchronizeScene => 'Resynchronize scene';

  @override
  String get resynchronizeSelection => 'Resynchronize selection';

  @override
  String get iReviewedNarrationTimingEmphasisPreview =>
      'I reviewed the narration, timing and emphasis preview.';

  @override
  String get penEmphasis => 'Pen emphasis';

  @override
  String get pinStart => 'Pin start';

  @override
  String get pinDuration => 'Pin duration';

  @override
  String get pinEmphasis => 'Pin emphasis';

  @override
  String get emphasis => 'Emphasis';

  @override
  String get cardCorners => 'Card corners';

  @override
  String get firstSpokenWord => 'First spoken word';

  @override
  String get lastSpokenWord => 'Last spoken word';

  @override
  String get startS => 'Start (s)';

  @override
  String get invalidSpeechTiming => 'Invalid speech timing.';

  @override
  String get invalidSceneSynchronizationPlan =>
      'Invalid scene synchronization plan.';

  @override
  String get linkElementSpokenPhrase => 'Link this element to a spoken phrase.';

  @override
  String get connectorDependenciesCannotScheduled =>
      'Connector dependencies cannot be scheduled.';

  @override
  String get drawConnectorAfterBothConnectedElements =>
      'Draw the connector after both connected elements.';

  @override
  String get pinnedTimeConflictsConnectedElements =>
      'A pinned time conflicts with its connected elements.';

  @override
  String get pinnedTimeOverlapsAnotherPenMovement =>
      'A pinned time overlaps another pen movement.';

  @override
  String get directAppearanceProposedBecauseDrawingTimeLimited =>
      'Direct appearance proposed because drawing time is limited.';

  @override
  String get elementStartsTooLateSpokenPhrase =>
      'This element starts too late for its spoken phrase.';

  @override
  String get drawingExtendsBeyondSpokenPhrase =>
      'Drawing extends beyond its spoken phrase.';

  @override
  String get reviewSpeechElementLink => 'Review the speech-to-element link.';

  @override
  String get pinnedEmphasisConflictsAvailableTime =>
      'A pinned emphasis conflicts with the available time.';

  @override
  String get optionalEmphasisOmittedPreserveSpeechSynchronization =>
      'Optional emphasis omitted to preserve speech synchronization.';

  @override
  String get penMovementsExceedNarration =>
      'The pen movements exceed the narration.';

  @override
  String get resolveSynchronizationConflictsBeforeApplying =>
      'Resolve synchronization conflicts before applying.';

  @override
  String get emphasisOverlapsNearbyArtwork =>
      'An emphasis overlaps nearby artwork.';

  @override
  String get localSpeechAnalysisRequiresMacOs =>
      'Local speech analysis requires macOS.';

  @override
  String get speechAnalysisBusy => 'Speech analysis is busy.';

  @override
  String get couldNotDownloadSpeechModel =>
      'Could not download the speech model.';

  @override
  String get speechAnalysisCancelled => 'Speech analysis cancelled.';

  @override
  String get invalidSpeechModel => 'Invalid speech model.';

  @override
  String get invalidSpeechLanguage => 'Invalid speech language.';

  @override
  String get downloadLocalSpeechModelFirst =>
      'Download the local speech model first.';

  @override
  String get couldNotAnalyzeRecording => 'Could not analyze the recording.';

  @override
  String get signScriptStudioBeforeSynchronizing =>
      'Sign in to Script Studio before synchronizing.';

  @override
  String get sceneSynchronizationRequiresVisualAnalysis =>
      'Scene synchronization requires visual analysis.';

  @override
  String get sceneChangedReopenSynchronizationReviewCurrentScene =>
      'The scene changed. Reopen synchronization to review the current scene.';

  @override
  String get downloadingLocalSpeechModel =>
      'Downloading the local speech model';

  @override
  String get preparingNarration => 'Preparing narration';

  @override
  String get analyzingNarration => 'Analyzing narration';

  @override
  String get understandingScene => 'Understanding the scene';

  @override
  String get preparingSynchronization => 'Preparing synchronization';

  @override
  String get chooseNarrationRecording => 'Choose a narration recording.';

  @override
  String get couldNotSynchronizeScene => 'Could not synchronize the scene.';

  @override
  String get onlyOneEmphasisAllowedPoint =>
      'Only one emphasis is allowed for this point.';

  @override
  String get emphasisMustFollowCompletedTarget =>
      'Emphasis must follow the completed target.';

  @override
  String get scriptTooLarge => 'Script is too large.';

  @override
  String get couldNotReadScript => 'Could not read the script.';

  @override
  String get audioTooLarge => 'Audio is too large.';

  @override
  String get chooseOneMoreDestinations => 'Choose one or more destinations.';

  @override
  String get exportProject => 'Export your project';

  @override
  String get unavailableOnPlatform => 'Unavailable on this platform.';

  @override
  String fps(Object rate) {
    return '$rate fps';
  }

  @override
  String get platforms => 'Platforms';

  @override
  String get editingFiles => 'Editing and files';

  @override
  String get whereWillYouPublish => 'Where will you publish?';

  @override
  String get youTubeVideo => 'YouTube video';

  @override
  String get youTubeShorts => 'YouTube Shorts';

  @override
  String get instagramReels => 'Instagram Reels';

  @override
  String get facebookReels => 'Facebook Reels';

  @override
  String get tikTokVideo => 'TikTok video';

  @override
  String get recommendedDeliverySettingsOriginalProjectStaysUnchanged =>
      'Recommended delivery settings. Your original project stays unchanged.';

  @override
  String get publishingLimitsDependOnAccountUploadMethod =>
      'Publishing limits depend on the account and upload method.';

  @override
  String get deliveryDetails => 'Delivery details';

  @override
  String get guidelines => 'Guidelines';

  @override
  String
  get matchingCompositionsPreparedOnceIdenticalDeliverySettingsShareOneFile =>
      'Matching compositions are prepared once. Identical delivery settings share one file.';

  @override
  String get filesSavedLocallyNothingUploadedPlatform =>
      'Files are saved locally. Nothing is uploaded to a platform.';

  @override
  String get prepareRequiredCompositions => 'Prepare required compositions';

  @override
  String get prepareApproveComposition => 'Prepare and approve composition';

  @override
  String exportFiles(Object count) {
    return 'Export files ($count)';
  }

  @override
  String get platformMp4CannotPreserveTransparencyUseEditingFiles =>
      'Platform MP4 cannot preserve transparency. Use editing files.';

  @override
  String get youTubeShortsMustAtMostThreeMinutesChooseYouTubeVideo =>
      'YouTube Shorts must be at most three minutes. Choose YouTube video or shorten a copy of the project.';

  @override
  String get prepareApproveRequiredCompositionsFirst =>
      'Prepare and approve the required compositions first.';

  @override
  String get chooseAtLeastOneDestination => 'Choose at least one destination.';

  @override
  String upMinutes(Object minutes) {
    return 'Up to $minutes minutes';
  }

  @override
  String get outputName => 'Output name';

  @override
  String get enterValidOutputName => 'Enter a valid output name.';

  @override
  String get cameraMovementsMustConnectSmoothly =>
      'Camera movements must connect smoothly.';

  @override
  String get openLargerPreview => 'Open larger preview';

  @override
  String get compositionGuidanceOptional => 'Composition guidance (optional)';

  @override
  String get exampleKeepTitleTogetherCenterDiagram =>
      'For example: keep the title together and center the diagram.';

  @override
  String get exportMultipleVersions => 'Export multiple versions';

  @override
  String get original => 'Original';

  @override
  String get cameraMoveFocusesOnArtworkBeforeItAppears =>
      'A camera move focuses on artwork before it appears.';

  @override
  String get outputVersion => 'Output version';

  @override
  String get originalComposition => 'Original composition ✓';

  @override
  String get ready => 'Ready';

  @override
  String get needsUpdating => 'Needs updating';

  @override
  String get prepareAnotherSize => 'Prepare another size';

  @override
  String get reviewUpdateOutput => 'Review or update output';

  @override
  String get removeOutputVersion => 'Remove output version';

  @override
  String get prepareOutputVersion => 'Prepare output version';

  @override
  String get smartPreparation => 'Smart preparation';

  @override
  String get fitIntactArtwork => 'Fit intact artwork';

  @override
  String preparingScene(Object count) {
    return 'Preparing scene $count';
  }

  @override
  String get approveOutputVersion => 'Approve output version';

  @override
  String
  get artworkAudioSharedVersionOnlyChangesCompositionReviewEverySceneBeforeApproval =>
      'Artwork and audio are shared. This version only changes the composition. Review every scene before approval.';

  @override
  String get iReviewedCompositionLetteringRelationshipsEveryScene =>
      'I reviewed the composition, lettering and relationships in every scene.';

  @override
  String get outputNeedsUpdatingSourceProjectChanged =>
      'This output needs updating. The source project changed.';

  @override
  String get invalidOutputDimensions => 'Invalid output dimensions.';

  @override
  String get outputMustRetainEverySceneExactlyOnce =>
      'The output must retain every scene exactly once.';

  @override
  String get outputMustRetainEveryElementExactlyOnce =>
      'The output must retain every element exactly once.';

  @override
  String get invalidElementPlacement => 'Invalid element placement.';

  @override
  String get someArtworkLiesOutsideOutputFrame =>
      'Some artwork lies outside the output frame.';

  @override
  String get keepGroupedArtworkTogether => 'Keep grouped artwork together.';

  @override
  String get sceneHasManualCameraMovementKeepLayoutTogetherReviewCameraFirst =>
      'This scene has manual camera movement. Keep its layout together or review its camera first.';

  @override
  String get manualCameraMovementMustPreserved =>
      'Manual camera movement must be preserved.';

  @override
  String get cameraTimingMustStayInsideOriginalScene =>
      'Camera timing must stay inside the original scene.';

  @override
  String get cameraFramingMustStayInsideOutput =>
      'Camera framing must stay inside the output.';

  @override
  String get visualPlanningUnavailable => 'Visual planning is unavailable.';

  @override
  String get couldNotPrepareOutput => 'Could not prepare this output.';

  @override
  String
  get smartPreparationFailedSavedVersionsUnchangedRetryFitIntactArtwork =>
      'Smart preparation failed. Your saved versions are unchanged. Retry or fit intact artwork.';

  @override
  String upClipsMbPerScene(Object count, Object size) {
    return 'Up to $count clips and $size MB per scene.';
  }

  @override
  String seconds(Object time) {
    return '$time seconds';
  }

  @override
  String get editAudio => 'Edit audio';

  @override
  String get saveTrim => 'Save trim';

  @override
  String get resetTrim => 'Reset trim';

  @override
  String get previewOriginalAudio => 'Preview original audio';

  @override
  String get audioPlayhead => 'Audio playhead';

  @override
  String playheadS(Object time) {
    return 'Playhead: ${time}s';
  }

  @override
  String keptDurationS(Object duration) {
    return 'Kept duration: ${duration}s';
  }

  @override
  String get dragTrimHandlesKeepRangeMovePlayheadAuditionAnyPoint =>
      'Drag the trim handles to keep a range. Move the playhead to audition any point.';

  @override
  String get replaceAudio => 'Replace audio';

  @override
  String get reorderAudioClips => 'Reorder audio clips';

  @override
  String get chooseOneMoreRecordingsAddScene =>
      'Choose one or more recordings to add to this scene.';

  @override
  String get sceneAudioClips => 'Scene audio clips';

  @override
  String get manageSceneAudioClips => 'Manage scene audio clips';

  @override
  String get addAudioClips => 'Add audio clips';

  @override
  String
  get addRecordingsReviewTheirOrderThenApplyOnceChangesRemainDraftUntil =>
      'Add recordings, review their order, then apply once. Changes remain a draft until applied.';

  @override
  String get arrangeClipsConsecutively => 'Arrange clips consecutively';

  @override
  String startsAtSDurationS(Object start, Object duration) {
    return 'Starts at ${start}s · duration ${duration}s';
  }

  @override
  String get startSceneSeconds => 'Start in scene (seconds)';

  @override
  String get extendSceneHoldFitAudio => 'Extend the scene hold to fit audio';

  @override
  String audioImportFailed(Object files) {
    return 'Audio import failed: $files';
  }

  @override
  String get unableImportAudio => 'Unable to import audio.';

  @override
  String get tooManyAudioClips => 'Too many audio clips.';

  @override
  String get invalidAudioTiming => 'Invalid audio timing.';

  @override
  String get voiceoverClipsCannotOverlap => 'Voiceover clips cannot overlap.';

  @override
  String get audioStillLoading => 'Audio is still loading.';

  @override
  String get sceneChangedReopenAudioEditing =>
      'The scene changed. Reopen audio editing.';

  @override
  String get audioExceedsSceneExtendSceneHoldAdjustTiming =>
      'Audio exceeds the scene. Extend the scene hold or adjust timing.';

  @override
  String secondsAbbreviationValue(Object seconds) {
    return '${seconds}s';
  }

  @override
  String get reviewRepairedScene => 'Review repaired scene';

  @override
  String get markEntireElement => 'Mark entire element';

  @override
  String get describeEachMarkedElementBeforeBatchGeneration =>
      'Describe each marked element before batch generation.';

  @override
  String get allowReplacingExistingPixelsInsideArea =>
      'Allow replacing existing pixels inside this area';

  @override
  String
  get useDamagedCutEdgesPixelsOutsideMarkedAreaRemainProtectedReviewAgain =>
      'Use for damaged cut edges. Pixels outside the marked area remain protected. Review again after changing this option.';

  @override
  String get generateAllMarkedProposals => 'Generate all marked proposals';

  @override
  String get couldNotOpenArtworkCompletionTryAgain =>
      'Could not open artwork completion. Try again.';

  @override
  String get completeSelectedArtworkAi => 'Complete selected artwork with AI';

  @override
  String
  get markTransparentMissingAreasDescribeMissingPartExistingPixelsProtectedByDefault =>
      'Mark transparent missing areas and describe the missing part. Existing pixels are protected by default. Hidden details are inferred; review each proposal before applying.';

  @override
  String get originalDragMarkRepairArea =>
      'Original · drag to mark the repair area';

  @override
  String get proposedDrawingInspectBeforeApproval =>
      'Proposed drawing · inspect before approval';

  @override
  String get describeMissingPart => 'Describe the missing part';

  @override
  String get iReviewedApproveElement => 'I reviewed and approve this element';

  @override
  String get generateRepairProposal => 'Generate repair proposal';

  @override
  String get applyApprovedRepairs => 'Apply approved repairs';

  @override
  String get projectChangedReopenArtworkCompletion =>
      'The project changed. Reopen artwork completion.';

  @override
  String get selectVisibleUnlockedReferenceImagesOnly =>
      'Select visible, unlocked reference images only.';

  @override
  String get unablePrepareSafeRepairOriginalArtworkUnchanged =>
      'Unable to prepare a safe repair. Original artwork is unchanged.';

  @override
  String get ideasStartLine => 'Your ideas start with a line';

  @override
  String ideas(Object highlight) {
    return 'Your ideas $highlight';
  }

  @override
  String get startLine => 'start with a line';

  @override
  String get turnIdeasIntoDrawnVideo => 'Turn your ideas into a drawn video';

  @override
  String get continueWhereYouLeftOff => 'Continue where you left off';

  @override
  String get restore => 'Restore';

  @override
  String get searchProjects => 'Search projects';

  @override
  String get noMatchingProjects => 'No matching projects';

  @override
  String get startupSound => 'Startup sound';

  @override
  String get preparingDrawingSpace => 'Preparing drawing space…';

  @override
  String get unablePrepareDrawingSpace => 'Unable to prepare drawing space';

  @override
  String get drawingOrderContainsDuplicateElements =>
      'Drawing order contains duplicate elements.';

  @override
  String get drawingOrder => 'Drawing order';

  @override
  String get orderWholeScene => 'Order whole scene';

  @override
  String get orderSelection => 'Order selection';

  @override
  String remainingElements(Object count) {
    return 'Remaining elements: $count';
  }

  @override
  String get undoLastChoice => 'Undo last choice';

  @override
  String get restartOrder => 'Restart order';

  @override
  String get selectedElementsKeepTheirSlotsClicksChangeTheirOrderWithinSlots =>
      'Selected elements keep their slots; clicks change their order within those slots.';

  @override
  String get clickedElementsDrawFirstRemainingElementsKeepTheirRelativeOrder =>
      'Clicked elements draw first; the remaining elements keep their relative order.';

  @override
  String
  get visibleGroupMembersKeepTheirRelativeOrderHiddenElementsKeepTheirPositions =>
      'Visible group members keep their relative order; hidden elements keep their positions.';

  @override
  String drawingOrderDescription(Object order, Object name) {
    return 'Drawing order $order: $name';
  }

  @override
  String get drawingOrderChangedStartAgain =>
      'Drawing order changed. Start again.';

  @override
  String get drawingOrderRequiresUniqueGraphicIds =>
      'Drawing order requires unique graphic IDs.';

  @override
  String get textChangedRemovedReopenItEditLatestVersion =>
      'This text changed or was removed. Reopen it to edit the latest version.';

  @override
  String get displayPlaybackRange => 'Display and playback range';

  @override
  String get playProject => 'Play project';

  @override
  String get playScene => 'Play scene';

  @override
  String get previewSelection => 'Preview selection';

  @override
  String get cameraEditDiscardedBecauseProjectChanged =>
      'Camera edit discarded because the project changed.';

  @override
  String get enableCameraMovement => 'Enable camera movement';

  @override
  String get backLibrary => 'Back to library';

  @override
  String get focusOnElements => 'Focus on elements';

  @override
  String get freeMovement => 'Free movement';

  @override
  String get advanced => 'Advanced';

  @override
  String get enabled => 'Enabled';

  @override
  String get cameraTimesRelativeCurrentScene =>
      'Camera times are relative to the current scene.';

  @override
  String
  get framingPreviewShowsCompletedArtworkScenePlaybackKeepsDrawingTiming =>
      'Framing preview shows completed artwork. Scene playback keeps the drawing timing.';

  @override
  String get startFrame => 'Start frame';

  @override
  String get endFrame => 'End frame';

  @override
  String get useCurrentView => 'Use current view';

  @override
  String get movementDurationS => 'Movement duration (s)';

  @override
  String get returnPreviousView => 'Return to previous view';

  @override
  String get previewMovement => 'Preview movement';

  @override
  String get saveMovement => 'Save movement';

  @override
  String get deleteMovement => 'Delete movement';

  @override
  String get addCameraMovement => 'Add camera movement';

  @override
  String get showPlayhead => 'Show playhead';

  @override
  String get displayedPeriod => 'Displayed period';

  @override
  String get loopRange => 'Loop range';

  @override
  String get adjustPreviewRange => 'Adjust preview range';

  @override
  String get project => 'Project';

  @override
  String get scene => 'Scene';

  @override
  String get selection => 'Selection';

  @override
  String get fitProject => 'Fit project';

  @override
  String get fitCurrentScene => 'Fit current scene';

  @override
  String get fitSelection => 'Fit selection';

  @override
  String get timelineView => 'Timeline view';

  @override
  String get visibleTime => 'Visible time';

  @override
  String get resizeTimeline => 'Resize timeline';

  @override
  String get dragResizeArrowKeysWhenFocused =>
      'Drag to resize · arrow keys when focused';

  @override
  String get time => 'Time';

  @override
  String get voiceover => 'Voiceover';

  @override
  String get camera => 'Camera';

  @override
  String get scenes => 'Scenes';

  @override
  String get drawingSound => 'Drawing sound';

  @override
  String get backgroundMusic => 'Background music';

  @override
  String get showLayers => 'Show in layers';

  @override
  String get focusOnSelection => 'Focus on selection';

  @override
  String get spaceAroundSelection => 'Space around selection';

  @override
  String get updateFramingElements => 'Update framing from elements';

  @override
  String get missingFocusTargets => 'Missing focus targets';

  @override
  String get someFocusTargetsMissingSavedFramingPreserved =>
      'Some focus targets are missing. Saved framing is preserved.';

  @override
  String get hiddenTargetsExcludedWhenUpdatingFraming =>
      'Hidden targets are excluded when updating framing.';

  @override
  String get noVisibleFocusTargetsRemainSavedMotionCanStillPlayRemoved =>
      'No visible focus targets remain. Saved motion can still play or be removed.';

  @override
  String get selectAtLeastOneVisibleElement =>
      'Select at least one visible element.';

  @override
  String get selectionHasNoValidFocusBounds =>
      'This selection has no valid focus bounds.';

  @override
  String get waitSceneFinishLoading => 'Wait for the scene to finish loading.';

  @override
  String get selectionExceedsSupportedCameraFramingRange =>
      'Selection exceeds the supported camera framing range.';

  @override
  String
  get framingCapturedWhenAppliedMovingElementsChangingTimingUngroupingDoesNotChange =>
      'Framing is captured when applied. Moving elements, changing timing or ungrouping does not change it. Update framing explicitly to use current elements.';

  @override
  String get focus => 'Focus';

  @override
  String get scenePlayback => 'Scene playback';

  @override
  String get projectPlayback => 'Project playback';

  @override
  String get adjustTimingSeeFraming => 'Adjust timing to see framing';

  @override
  String get checkHighlightedSettings => 'Check highlighted settings.';

  @override
  String get focusDisabled => 'Focus disabled';

  @override
  String get savedCameraEffect => 'Saved camera effect';

  @override
  String get spaceAroundElement => 'Space around element';

  @override
  String get returnTransitionS => 'Return transition (s)';

  @override
  String get effectEndsAt => 'Effect ends at';

  @override
  String get enableFocusEffect => 'Enable focus effect';

  @override
  String get disableWithoutRemovingSettings =>
      'Disable without removing settings';

  @override
  String get removeFocusEffect => 'Remove focus effect';

  @override
  String get previewMotion => 'Preview motion';

  @override
  String get showFraming => 'Show framing';

  @override
  String get motionPreviewNotSaved => 'Motion preview · not saved';

  @override
  String get videoFramingEditorGuide => 'Video framing · editor guide';

  @override
  String get temporaryPlaybackAudio => 'Temporary playback · with audio';

  @override
  String get rangeStart => 'Range start';

  @override
  String get rangeEnd => 'Range end';

  @override
  String get fitRange => 'Fit range';

  @override
  String get fullTimeline => 'Full timeline';

  @override
  String get timeAroundSelection => 'Time around selection';

  @override
  String get loopOn => 'Loop on';

  @override
  String get loopOff => 'Loop off';

  @override
  String get cameraStaysFocusedUntilSceneEndsLaterCameraEffectsNotAllowed =>
      'The camera stays focused until the scene ends. Later camera effects are not allowed.';

  @override
  String get focusOnElement => 'Focus on element';

  @override
  String get previewSelectedSegment => 'Preview selected segment';

  @override
  String get previewRange => 'Preview range';

  @override
  String get loopSegment => 'Loop this segment';

  @override
  String get focusTransitionS => 'Focus transition (s)';

  @override
  String get focusHoldS => 'Focus hold (s)';

  @override
  String get returnStartingCamera => 'Return to starting camera';

  @override
  String get frameElementSmoothlyThenOptionallyReturn =>
      'Frame this element smoothly, then optionally return.';

  @override
  String
  get framingCapturedWhenAppliedMovingElementChangingTimingLaterDoesNotMove =>
      'Framing is captured when applied. Moving the element or changing its timing later does not move this effect.';

  @override
  String get temporaryPlaybackRangeProjectExportStayUnchanged =>
      'Temporary playback range. Your project and export stay unchanged.';

  @override
  String get beforeSelectionS => 'Before selection (s)';

  @override
  String get afterSelectionS => 'After selection (s)';

  @override
  String get enterValidTime => 'Enter a valid time.';

  @override
  String get invalidFocusTiming => 'Invalid focus timing.';

  @override
  String get selectOneVisibleElement => 'Select one visible element.';

  @override
  String get elementHasNoValidFocusBounds =>
      'This element has no valid focus bounds.';

  @override
  String get focusOverlapsExistingCameraEffectChooseAnotherTime =>
      'Focus overlaps an existing camera effect. Choose another time.';

  @override
  String get cameraHasInvalidStartState =>
      'The camera has an invalid start state.';

  @override
  String get noPlayableSegmentAvailable => 'No playable segment is available.';

  @override
  String get previewEndMustFollowStart => 'Preview end must follow its start.';

  @override
  String get selectVisibleElementPreview =>
      'Select a visible element to preview.';

  @override
  String get invalidPreviewMargin => 'Invalid preview margin.';

  @override
  String get moveOnly => 'Move only';

  @override
  String get dragSelectedElementsWithoutResizing =>
      'Drag selected elements without resizing';

  @override
  String get deleteSelectedElements => 'Delete selected elements';

  @override
  String get favorites => 'Favorites';

  @override
  String get addFavorites => 'Add to favorites';

  @override
  String get removeFavorites => 'Remove from favorites';

  @override
  String get starShapeFindItHere => 'Star a shape to find it here.';

  @override
  String get browseShapes => 'Browse shapes';

  @override
  String get couldNotSaveFavoritesTryAgain =>
      'Could not save favorites. Try again.';

  @override
  String get editShape => 'Edit shape';

  @override
  String get curvature => 'Curvature';

  @override
  String get arrowheadSize => 'Arrowhead size';

  @override
  String get reverseArrowDirection => 'Reverse arrow direction';

  @override
  String get resetShape => 'Reset shape';

  @override
  String get dragHandlesUseControlsBelow =>
      'Drag the handles or use the controls below.';

  @override
  String get lockImageLayersThenUsePenLineArrowToolAboveItAnnotations =>
      'Lock the image in Layers, then use the pen, line or arrow tool above it. Annotations draw in order with their own delay and drawing duration. Select both and Group to move or resize together.';

  @override
  String get importPngJpeg => 'Import PNG / JPEG';

  @override
  String get imageSettings => 'Image settings';

  @override
  String
  get imagesFollowDrawingOrderRemainVisibleUntilSceneEndsDurationControlsEntrance =>
      'Images follow the drawing order and remain visible until the scene ends. Duration controls the entrance.';

  @override
  String get instant => 'Instant';

  @override
  String get imageReveal => 'Image reveal';

  @override
  String get imageTiming => 'Image timing';

  @override
  String get imageFrameBackground => 'Image frame and background';

  @override
  String get imagePaddingPx => 'Image padding (px)';

  @override
  String get cornerRadiusPx => 'Corner radius (px)';

  @override
  String get frameWidthPx => 'Frame width (px)';

  @override
  String get frameColor => 'Frame color';

  @override
  String get imageBackground => 'Image background';

  @override
  String get dragOnOriginalImageCropOriginalKept =>
      'Drag on the original image to crop. The original is kept.';

  @override
  String get resetCrop => 'Reset crop';

  @override
  String get cropLeft => 'Crop left (%)';

  @override
  String get cropTop => 'Crop top (%)';

  @override
  String get cropWidth => 'Crop width (%)';

  @override
  String get cropHeight => 'Crop height (%)';

  @override
  String get couldNotApplyImageSettings => 'Could not apply image settings';

  @override
  String get couldNotLoadImage => 'Could not load image';

  @override
  String get dragReorderScenes => 'Drag to reorder scenes';

  @override
  String get couldNotCompleteProjectActionPleaseTryAgain =>
      'Could not complete the project action. Please try again.';

  @override
  String get repairUpdateApprovedArtwork =>
      'Repair and update approved artwork';

  @override
  String
  get detailedElementAnalysisTimedOutSavedArtworkUnchangedRetrySelectAnimationRegions =>
      'Detailed element analysis timed out. Saved artwork is unchanged. Retry or select animation regions manually.';

  @override
  String
  get analyzingDetailedElementBoundariesMayTakeSeveralMinutesYouCanCancelSaved =>
      'Analyzing detailed element boundaries. This may take several minutes; you can cancel. Saved artwork is unchanged.';

  @override
  String get numberScenes => 'Number of scenes';

  @override
  String get fromScript => 'From the script';

  @override
  String get betweenScenes => 'Between scenes';

  @override
  String get projectTransition => 'Project transition';

  @override
  String get cutEmptyBoard => 'Cut to an empty board';

  @override
  String get fadeEmptyBoard => 'Fade to an empty board';

  @override
  String get wipeEmptyBoard => 'Wipe to an empty board';

  @override
  String
  get eachSceneGetsSeparateFullResolutionImageGenerateApproveEachSceneThen =>
      'Each scene gets a separate full-resolution image. Generate and approve each scene, then add them in order.';

  @override
  String get planningAgainKeepsApprovedScenesAddsNewPlanUseAddSceneContinue =>
      'Planning again keeps approved scenes and adds a new plan. Use Add scene to continue the current sequence.';

  @override
  String get describeNextScene => 'Describe the next scene';

  @override
  String get addScene => 'Add scene';

  @override
  String get approvedScenes => 'Approved scenes';

  @override
  String get onlyApprovedScenesAdded => 'Only approved scenes are added.';

  @override
  String get planDidNotMatchRequestedSceneCountChooseCountPlanAgainSaved =>
      'The plan did not match the requested scene count. Choose a count and plan again. Saved artwork is unchanged.';

  @override
  String get signChatGptScriptStudioThenRetrySavedArtworkUnchanged =>
      'Sign in to ChatGPT from Script studio, then retry. Saved artwork is unchanged.';

  @override
  String
  get imageServiceRejectedAuthenticationAfterReconnectingYouNotSignedOutTryAgain =>
      'The image service rejected authentication after reconnecting. You are not signed out. Try again later. Saved artwork is unchanged.';

  @override
  String get imageGenerationLimitReachedWaitItResetSavedArtworkUnchanged =>
      'The image generation limit was reached. Wait for it to reset. Saved artwork is unchanged.';

  @override
  String get saveBoardSnapshotPng4k => 'Save board snapshot (PNG, 4K+)';

  @override
  String get savingSnapshot => 'Saving snapshot...';

  @override
  String get snapshotSaved => 'Snapshot saved';

  @override
  String get selectMove => 'Select and move';

  @override
  String get freehandPen => 'Freehand pen';

  @override
  String get drawLine => 'Draw line';

  @override
  String get drawArrow => 'Draw arrow';

  @override
  String get drawRectangle => 'Draw rectangle';

  @override
  String get drawEllipse => 'Draw ellipse';

  @override
  String get swoopingUnderline => 'Swooping underline';

  @override
  String get wavyUnderline => 'Wavy underline';

  @override
  String get zigzagUnderline => 'Zigzag underline';

  @override
  String get hatching => 'Hatching';

  @override
  String get looseOvalRing => 'Loose oval ring';

  @override
  String get bottomBracket => 'Bottom bracket';

  @override
  String get checkmark => 'Checkmark';

  @override
  String get crossMark => 'Cross mark';

  @override
  String get spiral => 'Spiral';

  @override
  String get cornerFrame => 'Corner frame';

  @override
  String get chooseShapeThenDragOnCanvas =>
      'Choose a shape, then drag on the canvas';

  @override
  String get doodlePresets => 'Doodle presets';

  @override
  String get doodleLibrary => 'Doodle library';

  @override
  String get underlines => 'Underlines';

  @override
  String get arrows => 'Arrows';

  @override
  String get framesBrackets => 'Frames & brackets';

  @override
  String get marksAccents => 'Marks & accents';

  @override
  String get shadingTexture => 'Shading & texture';

  @override
  String get doubleUnderline => 'Double underline';

  @override
  String get loopingFlourish => 'Looping flourish';

  @override
  String get scribbleGround => 'Scribble ground';

  @override
  String get curvedArrow => 'Curved arrow';

  @override
  String get emphasisRays => 'Emphasis rays';

  @override
  String get underbrace => 'Underbrace';

  @override
  String get savedPalettes => 'Saved palettes';

  @override
  String get loadingPalettes => 'Loading palettes';

  @override
  String get couldNotLoadPalettes => 'Could not load palettes';

  @override
  String get couldNotSavePalettes => 'Could not save palettes';

  @override
  String get savePalette => 'Save palette';

  @override
  String get paletteName => 'Palette name';

  @override
  String get deletePalette => 'Delete palette';

  @override
  String get deletePaletteConfirmation => 'Delete palette?';

  @override
  String get saveCurrentRecentColorsAsNamedPalette =>
      'Save your current and recent colors as a named palette.';

  @override
  String get includesCurrentRecentColorsSavedSeparatelyDrawing =>
      'Includes current and recent colors. Saved separately from the drawing.';

  @override
  String get up12PalettesDeleteOneSaveAnother =>
      'Up to 12 palettes. Delete one to save another.';

  @override
  String get enterPaletteNameUp40Characters =>
      'Enter a palette name (up to 40 characters)';

  @override
  String get paletteNameAlreadyExists =>
      'A palette with this name already exists';

  @override
  String get recentColors => 'Recent colors';

  @override
  String get couldNotSaveRecentColors => 'Could not save recent colors';

  @override
  String get customColor => 'Custom color';

  @override
  String get hue => 'Hue';

  @override
  String get colorSaturationBrightness => 'Color saturation and brightness';

  @override
  String get enterSixHexDigits => 'Enter six HEX digits';

  @override
  String get drawingColor => 'Drawing color';

  @override
  String get drawingThickness => 'Drawing thickness';

  @override
  String get finishDrawing => 'Finish drawing';

  @override
  String get imageRegionApproveSvgConversionHandDrawing =>
      'Image region: approve SVG conversion for hand drawing.';

  @override
  String get addImagesApprovedSvgImagesHaveNoPenPaths =>
      'Add images and approved SVG — images have no pen paths';

  @override
  String get addApprovedSvgElementsProject =>
      'Add approved SVG elements to project';

  @override
  String get reviewSvgDetail => 'Review SVG detail';

  @override
  String
  get imagesAppearCompleteUnlessImageAnimationEnabledProjectSettingsWhenRegionsExist =>
      'Images appear complete unless image animation is enabled in project settings. When regions exist, only those regions are added. Approved SVG regions use the normal vector drawing settings.';

  @override
  String get suggestDetailedElementRegions =>
      'Suggest detailed element regions';

  @override
  String get convertRegionsDetailedSvgLocally =>
      'Convert regions to detailed SVG locally';

  @override
  String
  get reviewRegionBoundariesBeforeConvertingSvgTracingPreservesDetailApproximatelyPaperBackgrounds =>
      'Review region boundaries before converting. SVG tracing preserves detail approximately; paper backgrounds remain. Approve each vector preview independently.';

  @override
  String get vectorPreviewNotYetApproved => 'Vector preview — not yet approved';

  @override
  String get approvedSvgElement => 'Approved SVG element';

  @override
  String get approveSvgElement => 'Approve SVG element';

  @override
  String get exportApprovedSvgElements => 'Export approved SVG elements';

  @override
  String get animateReferenceImages => 'Animate reference images';

  @override
  String get offShowEachImageImmediatelyOnUseSelectedEntranceStyle =>
      'Off: show each image immediately. On: use the selected entrance style.';

  @override
  String get unableOpenVisualReferenceStudioProjectUnchanged =>
      'Unable to open visual reference studio. Your project is unchanged.';

  @override
  String get couldNotSaveDirectorProfileSelectionArtworkUnchanged =>
      'Could not save the director profile. Your selection and artwork are unchanged.';

  @override
  String get visualReferenceStudio => 'Visual reference studio';

  @override
  String
  get useChatGptConnectionChooseVisualReferenceOnceThenReviewEachGenerated =>
      'Use your ChatGPT connection. Choose a visual reference once, then review each generated image before approval.';

  @override
  String get chooseVisualReference => 'Choose visual reference';

  @override
  String get planReferenceScenes => 'Plan reference scenes';

  @override
  String get candidatePreviewApprovedArtworkUnchanged =>
      'Candidate preview — approved artwork is unchanged';

  @override
  String get approveImage => 'Approve this image';

  @override
  String
  get regionsRetainOriginalPixelsPaperBackgroundTheyRevealAsImagesNotPen =>
      'Regions retain original pixels and paper background. They reveal as images, not pen paths. Only selected regions are added when regions exist.';

  @override
  String get dragOverRegionImage => 'Drag over a region in the image';

  @override
  String get selectAnimationRegions => 'Select animation regions';

  @override
  String get nameImageRegion => 'Name this image region';

  @override
  String get describeImageRevision => 'Describe an image revision';

  @override
  String get describeSceneRevision => 'Describe a scene revision';

  @override
  String get generateSceneReference => 'Generate scene with reference';

  @override
  String get proposeSceneRevision => 'Propose scene revision';

  @override
  String get generateImageReference => 'Generate image with reference';

  @override
  String get proposeImageRevision => 'Propose image revision';

  @override
  String get reviseSelectedElement => 'Revise selected element';

  @override
  String get removeRegion => 'Remove region';

  @override
  String get approveElementRevision => 'Approve element revision';

  @override
  String get addApprovedImagesProject => 'Add approved images to project';

  @override
  String get stopImageGeneration => 'Stop image generation';

  @override
  String
  get approvedImagesConvertAutomaticallySvgWhenAddedReadyPenDrawingRegionsEach =>
      'Approved images convert automatically to SVG when added, ready for pen drawing. With regions, each region becomes a separate editable SVG.';

  @override
  String
  get addingConvertsApprovedImagesSvgLocallyNewConversionsRemoveNearWhiteExterior =>
      'Adding converts approved images to SVG locally. New conversions remove near-white exterior backgrounds while preserving enclosed white areas. Review pale edges and shading before use.';

  @override
  String get convertsAutomaticallySvgWhenAdded =>
      'Converts automatically to SVG when added.';

  @override
  String
  get elementSeparationCouldNotFinishApprovedImagesCompletedElementsSavedContinueRetry =>
      'Element separation could not finish. Approved images and completed elements are saved. Continue to retry the remaining scenes.';

  @override
  String get clearRecentProjects => 'Clear recent projects';

  @override
  String get recentListClearedProjectFilesKept =>
      'Recent list cleared. Project files are kept.';

  @override
  String get removedRecentsProjectFileKept =>
      'Removed from recents. Project file is kept.';

  @override
  String get couldNotUpdateRecentProjectsPleaseTryAgain =>
      'Could not update recent projects. Please try again.';

  @override
  String get couldNotOpenProjectLocationFileMayHaveMovedInaccessible =>
      'Could not open the project location. The file may have moved or be inaccessible.';

  @override
  String get noRecentProjectsOpenProjectAddItHere =>
      'No recent projects. Open a project to add it here.';

  @override
  String get localProjectSnapshot => 'Local project snapshot';

  @override
  String get dragReorder => 'Drag to reorder';

  @override
  String get projectActions => 'Project actions';

  @override
  String get showFinder => 'Show in Finder';

  @override
  String get copyFilePath => 'Copy file path';

  @override
  String get moveUp => 'Move up';

  @override
  String get moveDown => 'Move down';

  @override
  String get removeRecents => 'Remove from recents';

  @override
  String get prepareAddApprovedScenes => 'Prepare and add approved scenes';

  @override
  String get advancedAdjustments => 'Advanced adjustments';

  @override
  String get separatingElements => 'Separating elements';

  @override
  String get convertingElementsSvg => 'Converting elements to SVG';

  @override
  String get stopPreparation => 'Stop preparation';

  @override
  String
  get automaticallySeparateElementsConvertThemSvgCompletedWorkReusedWhenYouContinue =>
      'Automatically separate elements and convert them to SVG. Completed work is reused when you continue.';

  @override
  String
  get preparationStoppedCompletedElementsSavedContinueFinishRemainingScenes =>
      'Preparation stopped. Completed elements are saved; continue to finish the remaining scenes.';

  @override
  String get addAsSvgPenDrawing => 'Add as SVG for pen drawing';

  @override
  String get processing => 'Processing…';

  @override
  String
  get svgConversionCouldNotFinishSavedImagesCompletedSvgElementsPreservedRetry =>
      'SVG conversion could not finish. Saved images and completed SVG elements are preserved. Retry, or split large images into smaller regions.';

  @override
  String
  get noChatGptModelReadyReturnScriptStudioRefreshConnectionSelectModel =>
      'No ChatGPT model is ready. Return to Script studio, refresh the connection and select a model. Saved artwork is unchanged.';

  @override
  String
  get couldNotCompleteStepSavedArtworkUnchangedCheckChatGptConnectionImage =>
      'Could not complete this step. Saved artwork is unchanged. Check ChatGPT connection and image availability.';

  @override
  String get customLayout => 'Custom layout';

  @override
  String get centralIdeaBranches => 'Central idea and branches';

  @override
  String get sequentialSteps => 'Sequential steps';

  @override
  String get twoColumnComparison => 'Two-column comparison';

  @override
  String get layoutUpdatedLocallyReviewPreviewBeforeApproval =>
      'Layout updated locally. Review the preview before approval.';

  @override
  String get builtIllustration => 'Built-in illustration';

  @override
  String get compositionReview => 'Composition review';

  @override
  String
  get checkFocalIdeaReadableCaptionsMeaningfulConnectionsBeforeApproval =>
      'Check the focal idea, readable captions and meaningful connections before approval.';

  @override
  String get improveComposition => 'Improve this composition';

  @override
  String get reviewHowDrawingsRelateNoConnectionsDefined =>
      'Review how the drawings relate; no connections are defined.';

  @override
  String get headingMayDominateBoard => 'The heading may dominate the board.';

  @override
  String get someDrawingsMayTooSmallRead =>
      'Some drawings may be too small to read.';

  @override
  String get someElementsOverlapCheckOverlapIntentional =>
      'Some elements overlap. Check that the overlap is intentional.';

  @override
  String get choosingFontHereAppliesItWholeText =>
      'Choosing a font here applies it to the whole text.';

  @override
  String get arabicFont => 'Arabic font';

  @override
  String get englishFont => 'English font';

  @override
  String get oneFontBothLanguages => 'One font for both languages';

  @override
  String get separateArabicEnglishFonts => 'Separate Arabic and English fonts';

  @override
  String get mixedTextUsesEachLanguageFontWithinSameEditableText =>
      'Mixed text uses each language font within the same editable text.';

  @override
  String get automaticByTextLanguage => 'Automatic by text language';

  @override
  String get textDrawingStyle => 'Text and drawing style';

  @override
  String get titleFont => 'Title font';

  @override
  String get bodyFont => 'Body font';

  @override
  String get classicLineArt => 'Classic line art';

  @override
  String get coloredSketchnote => 'Colored sketchnote';

  @override
  String get fontsAffectEditableTextOnlyDrawingsKeepTheirOwnShapesColors =>
      'Fonts affect editable text only. Drawings keep their own shapes and colors.';

  @override
  String
  get cleanBoardConnectedVisualIdeasDarkInkRestrainedPastelFillsReviewEvery =>
      'Clean board, connected visual ideas, dark ink and restrained pastel fills. Review every scene before approval.';

  @override
  String get newDrawingStyleAppliesWhenYouPlanAgainExistingDrawingsKept =>
      'The new drawing style applies when you plan again. Existing drawings are kept.';

  @override
  String get designSettingsSavedFontChangesDoNotUseAiTokens =>
      'Design settings saved. Font changes do not use AI tokens.';

  @override
  String get coloredSketchnoteEditableTextSvgColorsAppearOnCompletion =>
      'Colored sketchnote · editable text and SVG · colors appear on completion';

  @override
  String get drawingRejectedInvalidSvgPathSyntaxSavedDrawingsUnchanged =>
      'Drawing rejected: invalid SVG path syntax. Saved drawings are unchanged.';

  @override
  String get drawingRejectedPathEmptyOutsideDrawingAreaSavedDrawingsUnchanged =>
      'Drawing rejected: a path is empty or outside the drawing area. Saved drawings are unchanged.';

  @override
  String
  get drawingRejectedUnsupportedColorUseRrggbbNoneSavedDrawingsUnchanged =>
      'Drawing rejected: unsupported color. Use #RRGGBB or none. Saved drawings are unchanged.';

  @override
  String get drawingRejectedPathHasNeitherStrokeNorFillSavedDrawingsUnchanged =>
      'Drawing rejected: a path has neither stroke nor fill. Saved drawings are unchanged.';

  @override
  String get drawingRejectedNoDrawableStrokesSavedDrawingsUnchanged =>
      'Drawing rejected: no drawable strokes. Saved drawings are unchanged.';

  @override
  String get drawingRejectedTooMuchVectorDataSavedDrawingsUnchanged =>
      'Drawing rejected: too much vector data. Saved drawings are unchanged.';

  @override
  String get drawingRejectedUnsupportedSvgFeaturesSavedDrawingsUnchanged =>
      'Drawing rejected: unsupported SVG features. Saved drawings are unchanged.';

  @override
  String signedAs(Object account) {
    return 'Signed in as $account';
  }

  @override
  String plan(Object plan) {
    return 'Plan: $plan';
  }

  @override
  String get signOut => 'Sign out';

  @override
  String get model => 'Model';

  @override
  String get reasoningEffort => 'Reasoning effort';

  @override
  String get signedSuccessfully => 'Signed in successfully.';

  @override
  String get signFailedPleaseTryAgain => 'Sign-in failed. Please try again.';

  @override
  String get finishSigningBrowserPageUpdatesAutomatically =>
      'Finish signing in in your browser. This page updates automatically.';

  @override
  String get signedOutSavedWorkStillAvailable =>
      'Signed out. Your saved work is still available.';

  @override
  String get couldNotSaveModelPreferencesCurrentSelectionStillWorks =>
      'Could not save model preferences. Your current selection still works.';

  @override
  String get effortNone => 'none';

  @override
  String get effortMinimal => 'minimal';

  @override
  String get effortLow => 'low';

  @override
  String get effortMedium => 'medium';

  @override
  String get effortHigh => 'high';

  @override
  String get effortXhigh => 'xhigh';

  @override
  String get effortMax => 'max';

  @override
  String get effortUltra => 'ultra';

  @override
  String get scriptStudio => 'Script studio';

  @override
  String get script => 'Script';

  @override
  String get scenesPreview => 'Scenes and preview';

  @override
  String get approvedLibrary => 'Approved library';

  @override
  String get connectCodex => 'Connect Codex';

  @override
  String get refreshConnection => 'Refresh connection';

  @override
  String get signChatGpt => 'Sign in with ChatGPT';

  @override
  String tokensSessionOut(Object input, Object output) {
    return 'Tokens this session: $input in / $output out';
  }

  @override
  String get stop => 'Stop';

  @override
  String get retryLoadingDrafts => 'Retry loading drafts';

  @override
  String get planFirstReuseApprovedDrawingsThenGenerateOnlyWhatMissing =>
      'Plan first, reuse approved drawings, then generate only what is missing.';

  @override
  String
  get codexReceivesScriptBriefMatchingLibraryDescriptionsWhenYouGenerateUsesChat =>
      'Codex receives your script, brief and matching library descriptions when you generate. Uses your ChatGPT account limits; no API key is used.';

  @override
  String get videoScript => 'Video script';

  @override
  String get audienceStyleRecurringCharacters =>
      'Audience, style and recurring characters';

  @override
  String
  get whiteboardClassicEditableSvgDrawingsOriginalColorsAppearOnCompletion =>
      'Whiteboard Classic · editable SVG drawings · original colors appear on completion';

  @override
  String get planScenes => 'Plan scenes';

  @override
  String get startScriptPlanScenes => 'Start with your script to plan scenes.';

  @override
  String get sceneHasMissingDrawingsGenerateThemChooseApprovedLibraryAssets =>
      'This scene has missing drawings. Generate them or choose approved library assets.';

  @override
  String get generateMissingDrawings => 'Generate missing drawings';

  @override
  String get approveSceneSaveDrawings => 'Approve scene and save drawings';

  @override
  String get approved => 'Approved';

  @override
  String get editableText => 'Editable text';

  @override
  String get reusedLibrary => 'Reused from library';

  @override
  String get draftDrawing => 'Draft drawing';

  @override
  String get newDrawingNeeded => 'New drawing needed';

  @override
  String get describeChangeScene => 'Describe a change to this scene';

  @override
  String get reviseSceneOnly => 'Revise this scene only';

  @override
  String get searchNamesCategoriesTags => 'Search names, categories and tags';

  @override
  String get openLibraryFolder => 'Open library folder';

  @override
  String get noApprovedDrawingsYet => 'No approved drawings yet.';

  @override
  String approvedSceneCount(Object count) {
    return 'Approved scenes: $count';
  }

  @override
  String get addApprovedScenesProject => 'Add approved scenes to project';

  @override
  String get chooseApprovedDrawing => 'Choose an approved drawing';

  @override
  String get replaceDraftPlan => 'Replace this draft plan?';

  @override
  String
  get newPlanReplacesDraftScenesAfterSuccessfulGenerationApprovedLibraryDrawingsProject =>
      'A new plan replaces these draft scenes after successful generation. Approved library drawings and your project stay available.';

  @override
  String get createNewPlan => 'Create new plan';

  @override
  String
  get automaticAttentionReviewCompleteSendSpecificFollowUpReconsiderCameraMotion =>
      'Automatic attention review is complete. Send a specific follow-up to reconsider camera motion.';

  @override
  String
  get keptExistingSemanticRevealEmphasisNoAdditionalCameraMovementNeeded =>
      'Kept the existing semantic reveal and emphasis; no additional camera movement was needed.';

  @override
  String get visualAttentionReviewUnavailableCompleteBoardKept =>
      'Visual attention review was unavailable; the complete board was kept.';

  @override
  String
  get independentContextBoundariesWereNotVerifiedCompleteBoardKeptInsteadAcceptingCrop =>
      'Independent context boundaries were not verified; the complete board was kept instead of accepting a crop.';

  @override
  String
  get optionalAttentionReviewDidNotApproveSafeCameraChangeCompleteBoardKept =>
      'The optional attention review did not approve a safe camera change; the complete board was kept.';

  @override
  String get reviewingAttentionWithoutUnnecessaryCameraMovement =>
      'Reviewing attention without unnecessary camera movement…';

  @override
  String get readingCurrentSceneSpeech => 'Reading current scene speech…';

  @override
  String get cameraFocusCannotReplaceManualCameraMoves =>
      'Camera focus cannot replace manual camera moves.';

  @override
  String get invalidCameraFocusRequest => 'Invalid camera focus request.';

  @override
  String get readCurrentSceneSpeechBeforeFocusingCamera =>
      'Read current scene speech before focusing the camera.';

  @override
  String get invalidCameraFocusTarget => 'Invalid camera focus target.';

  @override
  String get focusTargetAlreadyFillsView =>
      'The focus target already fills the view.';

  @override
  String get phraseHasNoQuietCameraWindowAfterTargetAppears =>
      'This phrase has no quiet camera window after the target appears.';

  @override
  String get couldNotPreviewSceneTryRevisingDrawings =>
      'Could not preview this scene. Try revising its drawings.';

  @override
  String get pausePreview => 'Pause preview';

  @override
  String get previewDrawing => 'Preview drawing';

  @override
  String get installCodexOnDeviceThenReconnect =>
      'Install Codex on this device, then reconnect.';

  @override
  String get signChatGptThenRefreshConnection =>
      'Sign in to ChatGPT, then refresh the connection.';

  @override
  String get couldNotVerifyAccountLimitsTryReconnecting =>
      'Could not verify account limits. Try reconnecting.';

  @override
  String get codexLimitReachedSavedWorkStillAvailable =>
      'Your Codex limit is reached. Saved work is still available.';

  @override
  String get couldNotOpenSignTryAgain => 'Could not open sign-in. Try again.';

  @override
  String get connectionLostSavedDraftsAvailableReconnectContinue =>
      'Connection lost. Saved drafts are available; reconnect to continue.';

  @override
  String get stoppedCompletedDraftsSaved =>
      'Stopped. Completed drafts are saved.';

  @override
  String get generatedResultInvalidPreviousDraftUnchanged =>
      'The generated result was invalid. Your previous draft is unchanged.';

  @override
  String get couldNotCompleteStepSavedWorkUnchangedTryAgain =>
      'Could not complete this step. Your saved work is unchanged. Try again.';

  @override
  String get connectedCodex => 'Connected to Codex.';

  @override
  String get finishSigningBrowserThenRefreshConnection =>
      'Finish signing in in your browser, then refresh the connection.';

  @override
  String get usingSavedPlanNoAiRequestNeeded =>
      'Using your saved plan. No AI request needed.';

  @override
  String get planSavedReviewScenesThenGenerateMissingDrawings =>
      'Plan saved. Review scenes, then generate missing drawings.';

  @override
  String get generatingMissingDrawings => 'Generating missing drawings…';

  @override
  String get previewReadyCheckDrawingAnimationBeforeApproval =>
      'Preview ready. Check the drawing animation before approval.';

  @override
  String get sceneApprovedDrawingsSavedReuse =>
      'Scene approved. Its drawings are saved for reuse.';

  @override
  String get people => 'people';

  @override
  String get technology => 'technology';

  @override
  String get education => 'education';

  @override
  String get business => 'business';

  @override
  String get objects => 'objects';

  @override
  String get symbols => 'symbols';

  @override
  String get nature => 'nature';

  @override
  String get health => 'health';

  @override
  String get redrawElement => 'Redraw this element';

  @override
  String get describeDrawingChange => 'Describe the drawing change';

  @override
  String get generateRevisedDrawing => 'Generate revised drawing';

  @override
  String get svgDrawingGuide => 'SVG drawing guide';

  @override
  String get cleanPathsMakeBetterPenAnimation =>
      'Clean paths make better pen animation.';

  @override
  String get howColorsAppear => 'How colors appear';

  @override
  String
  get duringDrawingMbsketchFollowsPathsUsingPenColorWidthProjectSettingsOriginal =>
      'During drawing, MBSketch follows paths using the pen color and width in project settings. Original SVG colors appear when the element is complete. The SVG alone does not enable gradual hand coloring.';

  @override
  String get trueVectorArtwork => 'True vector artwork';

  @override
  String get usePathsVectorShapesNotEmbeddedPngJpgImagesRenamingImageSvg =>
      'Use paths and vector shapes, not embedded PNG or JPG images. Renaming an image to SVG does not create drawable paths.';

  @override
  String get onePathPerPenStroke => 'One path per pen stroke';

  @override
  String get keepLineArtAsCenterlinePathsStrokeFillNoneWhereNoFill =>
      'Keep line art as centerline paths with stroke and fill=\"none\" where no fill is needed. Do not expand pen strokes into filled outlines: the pen may trace both edges instead of drawing one stroke. Check auto-traced images for this problem.';

  @override
  String get orderDirection => 'Order and direction';

  @override
  String
  get arrangeSvgElementsIntendedDrawingOrderWhilePreservingVisualStackingChooseEach =>
      'Arrange SVG elements in the intended drawing order while preserving visual stacking. Choose each path start and direction deliberately; separate strokes that need a pen lift. Layer names alone do not control animation.';

  @override
  String get smoothEfficientCurves => 'Smooth, efficient curves';

  @override
  String
  get useSmoothCurvesOnlyEnoughPointsPreserveShapeRemoveDuplicatePathsStray =>
      'Use smooth curves with only enough points to preserve the shape. Remove duplicate paths, stray points and accidental tiny segments. No single point count or file size guarantees quality.';

  @override
  String get cleanColorRegions => 'Clean color regions';

  @override
  String get closeIntendedColorRegionsSetFillFillRulePreserveHolesPreferFlat =>
      'Close intended color regions and set fill and fill-rule to preserve holes. Prefer flat colors for predictable results. Avoid duplicating shared boundaries, which can make the pen trace them again.';

  @override
  String get canvasMargins => 'Canvas and margins';

  @override
  String
  get provideValidViewBoxPositiveProportionalDimensionsLeaveRoomStrokeEdgesWithout =>
      'Provide a valid viewBox and positive, proportional dimensions. Leave room for stroke edges without excessive empty margins. Prefer numeric coordinates. A 1000 × 1000 viewBox defines coordinates, not image resolution.';

  @override
  String get simpleSelfContainedSvg => 'Simple, self-contained SVG';

  @override
  String
  get keepStylesInsideFilePreferExplicitFillStrokeStrokeWidthAvoidExternal =>
      'Keep styles inside the file; prefer explicit fill, stroke and stroke-width. Avoid external resources, blur, shadows, masks and complex clipping for the most predictable drawing. Effects can look different during animation and on completion.';

  @override
  String get textHandwriting => 'Text and handwriting';

  @override
  String
  get convertTextPathsPreserveAppearanceWithoutInstalledFontsRetainingArabicShapingJoined =>
      'Convert text to paths to preserve its appearance without installed fonts, retaining Arabic shaping and joined letters. Font outlines are not handwriting: natural writing requires the actual letter strokes in writing order.';

  @override
  String get previewAtFinalSize => 'Preview at the final size';

  @override
  String
  get checkBothAnimationFinishedArtworkAtIntendedSizeZoomAdjustPenWidth =>
      'Check both animation and finished artwork at the intended size and zoom. Adjust the pen width in the app. SVG paths do not need a 300 DPI setting; video sharpness also depends on export resolution and compression.';

  @override
  String get copyGuide => 'Copy guide';

  @override
  String get copyAiPrompt => 'Copy AI prompt';

  @override
  String get copiedClipboard => 'Copied to clipboard';

  @override
  String get couldNotCopySelectTextCopyItManually =>
      'Could not copy. Select the text and copy it manually.';

  @override
  String
  get createCompleteValidSvgDescribeDrawingPrepareItSequentialPenDrawingMbsketch =>
      'Create a complete, valid SVG for: [describe your drawing]. Prepare it for sequential pen drawing in MBSketch using the requirements below. Do not add hidden or duplicate guide paths. Deliver the SVG file.';

  @override
  String get holdAfterDrawingS => 'Hold after drawing (s)';

  @override
  String get keepCompletedSceneVisibleWhileNarrationContinues0AddsNoExtraTime =>
      'Keep the completed scene visible while narration continues. 0 adds no extra time.';

  @override
  String get graphitePencil => 'Graphite pencil';

  @override
  String get disableSnapping => 'Disable Snapping';

  @override
  String get enableSnapping => 'Enable Snapping';

  @override
  String get rotation => 'Rotation (°)';

  @override
  String get previewSoundThenSelectIt => 'Preview a sound, then select it.';

  @override
  String get value12SecondsWritingSound => '12 seconds · Writing sound';

  @override
  String get stopPreview => 'Stop preview';

  @override
  String get previewSound => 'Preview sound';

  @override
  String get unablePreviewAudio => 'Unable to preview audio.';

  @override
  String get pencilOnPaper => 'Pencil on paper';

  @override
  String get softWriting => 'Soft writing';

  @override
  String get chooseAudioFile => 'Choose audio file';

  @override
  String get onlyWhileDrawing => 'Only while drawing';

  @override
  String get finePen => 'Fine pen';

  @override
  String get frontMarker => 'Front marker';

  @override
  String get writingMarker => 'Writing marker';

  @override
  String get blueMarker => 'Blue marker';

  @override
  String get darkSkinMarker => 'Dark skin marker';

  @override
  String get technicalPen => 'Technical pen';

  @override
  String get wheatSkinBlackPencil => 'Wheat skin black pencil';

  @override
  String get wheatSkinBlackFineliner => 'Wheat skin black fineliner';

  @override
  String get wheatSkinInkPen => 'Wheat skin ink pen';

  @override
  String get loadMoreGraphics => 'Load more graphics';

  @override
  String get libraryCleanup => 'Library cleanup';

  @override
  String get scanClean => 'Scan and clean';

  @override
  String get noInvalidGraphicsFound => 'No invalid graphics found.';

  @override
  String removedInvalidGraphics(Object count) {
    return 'Removed $count invalid graphics.';
  }

  @override
  String get close => 'Close';

  @override
  String get svgImportResults => 'SVG import results';

  @override
  String importedGraphics(Object count) {
    return 'Imported $count graphics.';
  }

  @override
  String get couldNotImportFiles => 'Could not import these files:';

  @override
  String get previewGraphicsBeforeExporting =>
      'Preview these graphics before exporting:';

  @override
  String get manageLibrary => 'Manage library';

  @override
  String get libraryChangesDoNotRemoveGraphicsAlreadyPlacedScenes =>
      'Library changes do not remove graphics already placed in scenes.';

  @override
  String get noSavedGraphicsFound => 'No saved graphics found.';

  @override
  String get unableUpdateLibraryPleaseTryAgain =>
      'Unable to update the library. Please try again.';

  @override
  String get svgImportedOriginalMarginsProtectStrokeEdges =>
      'SVG imported with its original margins to protect stroke edges.';

  @override
  String
  get svgImportedSomeEffectsMayLookDifferentDuringDrawingPreviewAnimationBefore =>
      'SVG imported. Some effects may look different during drawing. Preview the animation before exporting.';

  @override
  String get previewHands => 'Preview hands';

  @override
  String get chooseDrawingHand => 'Choose a drawing hand';

  @override
  String get importPngProjectSettings => 'Import a PNG in project settings';

  @override
  String get unlockLayer => 'Unlock layer';

  @override
  String get lockLayer => 'Lock layer';

  @override
  String get hideLayer => 'Hide layer';

  @override
  String get showLayer => 'Show layer';

  @override
  String get dragReorderLayers => 'Drag to reorder layers';

  @override
  String get topLayersDrawLastDragHandleReorder =>
      'Top layers draw last. Drag the handle to reorder.';

  @override
  String get bundledArabicFont => 'Bundled Arabic font';

  @override
  String get arabicTextUsesBundledNotoSansArabicFont =>
      'Arabic text uses the bundled Noto Sans Arabic font.';

  @override
  String get selectedFontMissingCharactersChooseArabicFont =>
      'The selected font is missing characters. Choose an Arabic font.';

  @override
  String get fontFamily => 'Font family';

  @override
  String get fontStyle => 'Font style';

  @override
  String get regular => 'Regular';

  @override
  String get bold => 'Bold';

  @override
  String get italic => 'Italic';

  @override
  String get boldItalic => 'Bold Italic';

  @override
  String get underline => 'Underline';

  @override
  String get strikethrough => 'Strikethrough';

  @override
  String get textColor => 'Text color';

  @override
  String get writeText => 'Write your text';

  @override
  String get livePreview => 'Live preview';

  @override
  String get writeTextPreviewIt => 'Write text to preview it';

  @override
  String get sameOutlinesUsedOnCanvasExport =>
      'The same outlines used on the canvas and in export.';

  @override
  String get searchFonts => 'Search fonts';

  @override
  String get bundledFont => 'Bundled font';

  @override
  String get importedFileSuppliesOwnFontFaceChooseBoldItalicFileAnotherStyle =>
      'Matching styles from this family are selected automatically. If a style is missing, add its file to the font library.';

  @override
  String get unableOpenFontFile => 'Unable to open this font file.';

  @override
  String get unableSaveFontFile => 'Unable to save this font file.';

  @override
  String get importSaveFontTtfOtf => 'Import and save font (TTF / OTF)';

  @override
  String get importSaveFont => 'Import and save font';

  @override
  String get savedFontsStayAvailableMbsketchIfOriginalFileRemoved =>
      'Saved fonts stay available in MBSketch if the original file is removed.';

  @override
  String get savedMbsketch => 'Saved in MBSketch';

  @override
  String get includedMbsketch => 'Included with MBSketch';

  @override
  String get deviceFonts => 'Device fonts';

  @override
  String get availableOffline => 'Available offline';

  @override
  String get saveWhenSelected => 'Save when selected';

  @override
  String get removeSavedFont => 'Remove saved font';

  @override
  String get removeSavedFontConfirmation => 'Remove saved font?';

  @override
  String get textAlreadyUsingFontKeepsEmbeddedCopy =>
      'Text already using this font keeps its embedded copy.';

  @override
  String get unableRenderFontChooseAnotherFontFile =>
      'Unable to render this font. Choose another font file.';

  @override
  String get chooseFontAdjustStylePreviewActualDrawingBeforeAddingIt =>
      'Choose a font, adjust its style and preview the actual drawing before adding it.';

  @override
  String get b => 'B';

  @override
  String get i => 'I';

  @override
  String get u => 'U';

  @override
  String get secondsUnitUppercase => 'S';

  @override
  String get character => 'Character';

  @override
  String get rectangle => 'Rectangle';

  @override
  String get rectangleRounded => 'Rectangle-rounded';

  @override
  String get square => 'Square';

  @override
  String get squareRounded => 'Square-rounded';

  @override
  String get circle => 'Circle';

  @override
  String get ellipseVertical => 'Ellipse-Vertical';

  @override
  String get lineHorizontal => 'Line-Horizontal';

  @override
  String get triangle => 'Triangle';

  @override
  String get speechBubble => 'Speech-Bubble';

  @override
  String get thoughtBubble => 'Thought-Bubble';

  @override
  String get crossfadeValueLabel => 'crossfade';

  @override
  String get wipeValueLabel => 'wipe';

  @override
  String get noneValueLabel => 'none';

  @override
  String get secondsUnit => 's';

  @override
  String
  get complexScriptShapingNotYetEquivalentWpfImportOutlinedSvgReferenceGeometry =>
      'Complex-script shaping is not yet equivalent to WPF. Import outlined SVG for reference geometry.';

  @override
  String
  get relativeImplicitNestedSvgViewportDimensionsNotYetSupportedDuringStrokeDrawing =>
      'Relative or implicit nested SVG viewport dimensions are not yet supported during stroke drawing.';

  @override
  String
  get nestedSvgViewportClippingRequiresReferenceValidationViewportBoundsRetained =>
      'Nested SVG viewport clipping requires reference validation; viewport bounds retained.';

  @override
  String get svgClipPathNotYetSupportedDuringStrokeDrawing =>
      'This SVG clip path is not yet supported during stroke drawing.';

  @override
  String
  get svgClipMaskFilterRequiresReferenceValidationDuringStrokeDrawingViewportBounds =>
      'SVG clip/mask/filter requires reference validation during stroke drawing; viewport bounds retained.';

  @override
  String
  get percentageSvgGeometryRequiresReferenceValidationViewportBoundsRetained =>
      'Percentage SVG geometry requires reference validation; viewport bounds retained.';

  @override
  String get language => 'Language';

  @override
  String get tools => 'Tools';

  @override
  String get headerActions => 'Header actions';

  @override
  String get downloadArabicFonts => 'Download Arabic fonts';

  @override
  String
  get fontsSupportArabicEnglishDownloadOnceThenUseOfflineSelectedFontEmbedded =>
      'These fonts support Arabic and English. Download once, then use offline. The selected font is embedded when you save the project.';

  @override
  String get downloadedArabicEnglish => 'Downloaded • Arabic and English';

  @override
  String get arabicEnglishGoogleFonts => 'Arabic and English • Google Fonts';

  @override
  String get deviceFontsAlreadyInstalledButMayNotContainArabicLetters =>
      'Device fonts are already installed, but may not contain Arabic letters.';

  @override
  String get unableLoadFontsTryAgain => 'Unable to load fonts. Try again.';

  @override
  String get couldNotDownloadFontCheckConnectionTryAgain =>
      'Could not download the font. Check your connection and try again.';

  @override
  String get retry => 'Retry';

  @override
  String get appearance => 'Appearance';

  @override
  String get window => 'Window';

  @override
  String get selectAll => 'Select All';

  @override
  String get help => 'Help';

  @override
  String get aboutMbsketch => 'About MBSketch';

  @override
  String get whatSNew => 'What’s New';

  @override
  String get file => 'File';

  @override
  String get edit => 'Edit';

  @override
  String get view => 'View';

  @override
  String get light => 'light';

  @override
  String get darkModeValueLabel => 'dark';

  @override
  String get system => 'system';

  @override
  String get referencePalette => 'Reference palette';

  @override
  String get classicPalette => 'Classic palette';

  @override
  String get appearancePreferenceNotSavedSessionKeepsChoice =>
      'Appearance preference was not saved. This session keeps your choice.';

  @override
  String get newProject => 'New Project';

  @override
  String get openProject => 'Open Project';

  @override
  String get openedCachedCopyUseOpenProjectReconnectOriginalFileSaveNewCopy =>
      'Opened the cached copy. Use Open Project to reconnect the original file, or save a new copy.';

  @override
  String get updateProject => 'Update Project';

  @override
  String get saveNewCopy => 'Save a New Copy';

  @override
  String get savingProjectStatus => 'Saving project…';

  @override
  String get projectUpdated => 'Project updated';

  @override
  String get projectFileChangedOutsideMbsketchReopenItSaveNewCopy =>
      'Project file changed outside MBSketch. Reopen it or save a new copy.';

  @override
  String get couldNotUpdateProjectReopenFileSaveNewCopy =>
      'Could not update the project. Reopen the file or save a new copy.';

  @override
  String get projectSavedButRecentProjectsListCouldNotUpdated =>
      'Project saved, but the recent projects list could not be updated.';

  @override
  String get saveProject => 'Save Project';

  @override
  String get closeProject => 'Close Project';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get done => 'Done';

  @override
  String get apply => 'Apply';

  @override
  String get create => 'Create';

  @override
  String get remove => 'Remove';

  @override
  String get delete => 'Delete';

  @override
  String get discard => 'Discard';

  @override
  String get undo => 'Undo';

  @override
  String get redo => 'Redo';

  @override
  String
  get elementOutlinesOverlapOnVisiblePixelsReviewIsolateElementBeforeConvertingShared =>
      'Element outlines overlap on visible pixels. Review Isolate element before converting; shared pixels must belong to one element only.';

  @override
  String get isolateElement => 'Isolate element';

  @override
  String get previewIsolatedElement => 'Preview isolated element';

  @override
  String
  get outlineOnlyElementCloseEachOutlineThenAddSeparateOutlinesDisconnectedDetails =>
      'Outline only this element. Close each outline, then add separate outlines for disconnected details. Existing pixels are preserved; nearby objects stay outside.';

  @override
  String get closeOutline => 'Close outline';

  @override
  String get undoOutline => 'Undo outline';

  @override
  String get redrawOutlines => 'Redraw outlines';

  @override
  String get applyIsolation => 'Apply isolation';

  @override
  String get clearPrompt => 'Clear prompt';

  @override
  String get undoClear => 'Undo clear';

  @override
  String get clearsPromptUnapprovedScenesKeepsReferenceApprovedArtwork =>
      'Clears the prompt and unapproved scenes; keeps the reference and approved artwork.';

  @override
  String get promptClearedVisualReferenceApprovedArtworkKept =>
      'Prompt cleared. Visual reference and approved artwork are kept.';

  @override
  String get couldNotClearDraftSavedArtworkUnchanged =>
      'Could not clear the draft. Saved artwork is unchanged.';

  @override
  String get copy => 'Copy';

  @override
  String get cut => 'Cut';

  @override
  String get paste => 'Paste';

  @override
  String get duplicate => 'Duplicate';

  @override
  String get group => 'Group';

  @override
  String get saveImageDevice => 'Save image to device';

  @override
  String get selectImageFirst => 'Select an image first';

  @override
  String get imageSaved => 'Image saved';

  @override
  String get couldNotSaveImage => 'Could not save image';

  @override
  String get ungroup => 'Ungroup';

  @override
  String get copyGraphic => 'Copy Graphic';

  @override
  String get cutGraphic => 'Cut Graphic';

  @override
  String get pasteGraphic => 'Paste Graphic';

  @override
  String get createNextWhiteboardAnimation =>
      'Create your next whiteboard animation';

  @override
  String get automaticallySavedOnDevice => 'Automatically saved on this device';

  @override
  String get recentProjects => 'Recent Projects';

  @override
  String recover(Object title) {
    return 'Recover $title';
  }

  @override
  String sceneCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count scenes',
      one: '1 scene',
      zero: 'No scenes',
    );
    return '$_temp0';
  }

  @override
  String get libraryLabel => 'Library';

  @override
  String get searchLibrary => 'Search library';

  @override
  String get shapes => 'Shapes';

  @override
  String get graphics => 'Graphics';

  @override
  String get text => 'Text';

  @override
  String get templates => 'Templates';

  @override
  String get addText => 'Add Text';

  @override
  String get importSvg => 'Import SVG';

  @override
  String get characterSpeaking => 'Character Speaking';

  @override
  String get characterThinking => 'Character Thinking';

  @override
  String get characterCaption => 'Character with Caption';

  @override
  String get titleIntro => 'Title Intro';

  @override
  String get dartLearningAsyncGenerators => 'Dart Learning: Async Generators';

  @override
  String get action => 'Action';

  @override
  String get actions => 'Actions';

  @override
  String get preview => 'Preview';

  @override
  String get exportLabel => 'Export';

  @override
  String get layers => 'Layers';

  @override
  String get sceneSettings => 'Scene Settings';

  @override
  String get projectSettings => 'Project Settings';

  @override
  String get editText => 'Edit Text';

  @override
  String get delayS => 'Delay (s)';

  @override
  String get durationS => 'Duration (s)';

  @override
  String get width => 'Width';

  @override
  String get height => 'Height';

  @override
  String get fontSize => 'Font size';

  @override
  String get strokeWidth => 'Stroke width';

  @override
  String get x => 'X';

  @override
  String get y => 'Y';

  @override
  String get board => 'Board';

  @override
  String get whiteBoard => 'WhiteBoard';

  @override
  String get blackboard => 'Blackboard';

  @override
  String get greenboard => 'Greenboard';

  @override
  String get projectTitle => 'Project title';

  @override
  String get canvasBackground => 'Canvas background';

  @override
  String get audioTrim => 'Audio trim';

  @override
  String get trimEndSeconds => 'Trim end (seconds)';

  @override
  String get use0PlayEndAudio => 'Use 0 to play to the end of the audio.';

  @override
  String get audioTrimEndMustFollowStart =>
      'Audio trim end must follow its start.';

  @override
  String get audioVolume => 'Audio volume';

  @override
  String get removeAudio => 'Remove audio';

  @override
  String get cameraVoice => 'Camera and voice';

  @override
  String get formatDrawing => 'Format and drawing';

  @override
  String get transitionsAudio => 'Transitions and audio';

  @override
  String get decreaseStrokeWidth => 'Decrease stroke width';

  @override
  String get increaseStrokeWidth => 'Increase stroke width';

  @override
  String get drawingBackground => 'Drawing background';

  @override
  String get white => 'White';

  @override
  String get black => 'Black';

  @override
  String get green => 'Green';

  @override
  String get defaultBoard => 'Default board';

  @override
  String get transparent => 'Transparent';

  @override
  String get solidColor => 'Solid color';

  @override
  String get notebook => 'Notebook';

  @override
  String get graphPaper => 'Graph paper';

  @override
  String get cream => 'Cream';

  @override
  String get chalkboard => 'Chalkboard';

  @override
  String get softGradient => 'Soft gradient';

  @override
  String get warmWhite => 'Warm white';

  @override
  String get blueprint => 'Blueprint';

  @override
  String get kraft => 'Kraft';

  @override
  String get darkModeLabel => 'Dark';

  @override
  String get linen => 'Linen';

  @override
  String get brandedPaper => 'Branded paper';

  @override
  String get softPaper => 'Soft paper';

  @override
  String get showMyLogoSnapshots => 'Show my logo in snapshots';

  @override
  String get appliesSavedSnapshotsOnlyVideosDoNotIncludePersonalLogo =>
      'Applies to saved snapshots only. Videos do not include a personal logo.';

  @override
  String get bottomRight => 'Bottom right';

  @override
  String get bottomLeft => 'Bottom left';

  @override
  String get topRight => 'Top right';

  @override
  String get topLeft => 'Top left';

  @override
  String get paperFillsCanvasArtworkKeepsOriginalColors =>
      'Paper fills the canvas. Artwork keeps its original colors.';

  @override
  String get checkerboardPreviewGuideOnlyExportProRes4444MovFinalCutPng =>
      'Checkerboard is a preview guide only. Export ProRes 4444 MOV for Final Cut, or PNG frames to keep transparency. MP4 cannot retain alpha.';

  @override
  String get aspectRatio => 'Aspect Ratio';

  @override
  String get youTube19201080 => 'YouTube · 1920 × 1080';

  @override
  String get shortsReelsTikTok10801920 =>
      'Shorts / Reels / TikTok · 1080 × 1920';

  @override
  String get square10801080 => 'Square · 1080 × 1080';

  @override
  String get entranceStyle => 'Entrance Style';

  @override
  String get handDrawn => 'Hand Drawn';

  @override
  String get fade => 'Fade In';

  @override
  String get pop => 'Pop In';

  @override
  String get handStyle => 'Hand Style';

  @override
  String get lightSkin => 'Light Skin';

  @override
  String get darkSkin => 'Dark Skin';

  @override
  String get cartoon => 'Cartoon';

  @override
  String get scrapBook => 'Scrap Book';

  @override
  String get noneLabel => 'None';

  @override
  String get custom => 'Custom';

  @override
  String get choosePngHand => 'Choose PNG hand';

  @override
  String get changePngHand => 'Change PNG hand';

  @override
  String get sceneTransition => 'Scene Transition';

  @override
  String get outgoingTransition => 'Outgoing Transition';

  @override
  String get crossfadeLabel => 'Crossfade';

  @override
  String get wipeLabel => 'Wipe';

  @override
  String get inherit => 'Inherit';

  @override
  String get transitionDurationS => 'Transition duration (s)';

  @override
  String get backgroundMusicHeading => 'Background Music';

  @override
  String get sceneVoiceover => 'Scene Voiceover';

  @override
  String get sceneName => 'Scene name';

  @override
  String get addCameraEffect => 'Add Camera Effect';

  @override
  String get cameraEffect => 'Camera Effect';

  @override
  String cameraTimeRange(Object start, Object end) {
    return 'Camera ${start}s → ${end}s';
  }

  @override
  String get startFrameDragSetFocus => 'Start frame · drag to set focus';

  @override
  String get endFrameDragSetFocus => 'End frame · drag to set focus';

  @override
  String get startTimeS => 'Start time (s)';

  @override
  String get endTimeS => 'End time (s)';

  @override
  String get startFocusX => 'Start focus X';

  @override
  String get startFocusY => 'Start focus Y';

  @override
  String get endFocusX => 'End focus X';

  @override
  String get endFocusY => 'End focus Y';

  @override
  String get startZoom => 'Start zoom';

  @override
  String get endZoom => 'End zoom';

  @override
  String get easing => 'Easing';

  @override
  String get linear => 'Linear';

  @override
  String get easeIn => 'Ease In';

  @override
  String get easeOut => 'Ease Out';

  @override
  String get easeInOut => 'Ease In Out';

  @override
  String get trimStartSeconds => 'Trim start (seconds)';

  @override
  String get trimEnd0FullTrack => 'Trim end (0 = full track)';

  @override
  String volumePercent(Object value) {
    return 'Volume $value%';
  }

  @override
  String get unsavedChanges => 'Unsaved changes';

  @override
  String get saveUnsavedChanges => 'Save unsaved changes';

  @override
  String get saveVideoAnnotationDocumentBeforeLeaving =>
      'Save the video annotation document before leaving?';

  @override
  String get newEditsStillUnsaved => 'New edits are still unsaved.';

  @override
  String get openVideoAnnotationDocument => 'Open video annotation document';

  @override
  String get videoDocumentCouldNotOpened =>
      'Video document could not be opened.';

  @override
  String get locateOriginalVideo => 'Locate original video';

  @override
  String get locateOriginalVideoContentWillVerifiedBeforeReopening =>
      'Locate the original video. Its content will be verified before reopening.';

  @override
  String get saveVideoDocumentAs => 'Save video document as…';

  @override
  String get videoDocumentCouldNotSavedPreviousFileUnchanged =>
      'Video document could not be saved. The previous file is unchanged.';

  @override
  String get saveProjectBeforeClosing => 'Save your project before closing?';

  @override
  String get projectSaved => 'Project saved';

  @override
  String get addGraphicBeforeExporting => 'Add a graphic before exporting.';

  @override
  String get exportCancelledStatus => 'Export cancelled';

  @override
  String get exportSaved => 'Export saved';

  @override
  String get exportingVideo => 'Exporting video';

  @override
  String get cancelExport => 'Cancel export';

  @override
  String get mp4VideoH26430Fps => 'MP4 video · H.264 · 30 fps';

  @override
  String get movProRes4444Alpha30Fps => 'MOV · ProRes 4444 · Alpha · 30 fps';

  @override
  String get pngFrameSequenceZip30Fps => 'PNG frame sequence · ZIP · 30 fps';

  @override
  String
  get transparentBackgroundChooseMovFinalCutPngFramesMp4DoesNotPreserve =>
      'Transparent background: choose MOV for Final Cut or PNG frames. MP4 does not preserve transparency.';

  @override
  String get fontImported => 'Font imported';

  @override
  String get importOriginalFontTtfOtf => 'Import original font (TTF / OTF)';

  @override
  String get cameraEndMustFollowStart => 'Camera end must follow its start.';

  @override
  String get addSceneMenuAction => 'Add Scene';

  @override
  String get deleteScene => 'Delete Scene';

  @override
  String get duplicateScene => 'Duplicate Scene';

  @override
  String get previewScene => 'Preview Scene';

  @override
  String get saveAsTemplate => 'Save as Template';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get stopPreviewMenuAction => 'Stop Preview';

  @override
  String get backEditor => 'Back to editor';

  @override
  String get addBackgroundMusic => 'Add background music';

  @override
  String get addSceneVoiceover => 'Add scene voiceover';

  @override
  String get timelineZoom => 'Timeline Zoom In';

  @override
  String get timelineZoomOut => 'Timeline Zoom Out';

  @override
  String get zoom => 'Zoom In';

  @override
  String get zoomOut => 'Zoom Out';

  @override
  String get zoomFit => 'Zoom to Fit';

  @override
  String get zoomSelection => 'Zoom to Selection';

  @override
  String get alignLeft => 'Align Left';

  @override
  String get alignCenter => 'Align Center';

  @override
  String get moveTop => 'Move to Top';

  @override
  String get moveBottom => 'Move to Bottom';

  @override
  String get lockUnlock => 'Lock / unlock';

  @override
  String get showHide => 'Show / hide';

  @override
  String get rename => 'Rename';

  @override
  String get renameLibraryItem => 'Rename library item';

  @override
  String get name => 'Name';

  @override
  String get enterName => 'Enter a name';

  @override
  String manage(Object name) {
    return 'Manage $name';
  }

  @override
  String startupFailed(Object error) {
    return 'Startup failed: $error';
  }

  @override
  String recoverySaveFailed(Object error) {
    return 'Recovery save failed: $error';
  }

  @override
  String audio(Object error) {
    return 'Audio: $error';
  }

  @override
  String get quickPresets => 'Quick presets';

  @override
  String get chooseDestinationEditDimensions =>
      'Choose a destination or edit dimensions';

  @override
  String get swapDimensions => 'Swap dimensions';

  @override
  String get frameRateProgressive => 'Frame rate · progressive';

  @override
  String
  get resolutionChangesKeepDrawingCoordinatesDifferentAspectRatioChangesVisibleCanvas =>
      'Resolution changes keep drawing coordinates. A different aspect ratio changes the visible canvas.';

  @override
  String get transparencyProResCodecRequirement =>
      'Transparency requires ProRes 4444 / 4444 XQ.';

  @override
  String get chooseFormatFitsNextStep =>
      'Choose the format that fits your next step.';

  @override
  String get readyShareOnSocialMediaPlayOnMostDevices =>
      'Ready to share on social media or play on most devices.';

  @override
  String get compactVideoIncludesAudio => 'Compact video • Includes audio';

  @override
  String get mp4CannotPreserveTransparencyChooseMovPng =>
      'MP4 cannot preserve transparency. Choose MOV or PNG.';

  @override
  String get exportUnavailableOnPlatform => 'Unavailable on this platform.';

  @override
  String get highQualityVideoEditingFinalCutOtherEditors =>
      'High-quality video for editing in Final Cut and other editors.';

  @override
  String get transparentBackgroundIncludesAudio =>
      'Transparent background • Includes audio';

  @override
  String get editingQualityLargerFileIncludesAudio =>
      'Editing quality • Larger file • Includes audio';

  @override
  String get chooseProRes4444ProjectSettingsAlpha =>
      'Choose ProRes 4444 in Project Settings for alpha.';

  @override
  String get pngFramesZip => 'PNG frames · ZIP';

  @override
  String get numberedImageSequenceCompositingAnimationWorkflows =>
      'A numbered image sequence for compositing and animation workflows.';

  @override
  String get preservesTransparencyNoAudio =>
      'Preserves transparency • No audio';

  @override
  String get losslessImagesNoAudio => 'Lossless images • No audio';

  @override
  String get youLlChooseFileNameDestinationAfterRendering =>
      'You’ll choose the file name and destination after rendering.';

  @override
  String get startExport => 'Start export';

  @override
  String get renderingProjectFrames => 'Rendering your project frames…';

  @override
  String get finalizingExportFile => 'Finalizing the export file…';

  @override
  String get chooseWhereSaveWhenRenderingComplete =>
      'Choose where to save when rendering is complete.';

  @override
  String get strokeColor => 'Stroke color';

  @override
  String get continueLabel => 'Continue';

  @override
  String get fullHd => 'Full HD';

  @override
  String get arabicLanguage => 'Arabic';

  @override
  String get englishLanguage => 'English';

  @override
  String get loadingAppInfo => 'Loading app information…';

  @override
  String get appInfoLoadFailed =>
      'Could not load app information. Please try again.';

  @override
  String get directorPauseFailed =>
      'Could not pause audio. Your draft is unchanged. Try again.';

  @override
  String get untitledProject => 'Untitled Project';

  @override
  String get fontCatalogRefreshFailed =>
      'Some font lists could not be refreshed.';

  @override
  String get mcpServer => 'MCP server';

  @override
  String get mcpRunning => 'Sharing enabled';

  @override
  String get mcpTools => 'Tools • MCP';

  @override
  String get mcpStart => 'Connect';

  @override
  String get mcpDisclosure =>
      'Local apps can read unsaved changes. Your assistant may send data to a remote model. Disconnect or close the project to revoke access.';

  @override
  String get mcpFailed => 'Could not start the local server. Try again.';

  @override
  String get mcpInstructions =>
      'Paste the command first. Copy the token, then press Return in Terminal. Clear the clipboard afterwards.';

  @override
  String get mcpCopyToken => 'Copy private token';

  @override
  String get mcpVisualDisclosure =>
      'Also share layer names, hidden and visible text, layout, camera and audio timing, and rendered frames.';

  @override
  String get mcpVisualStart => 'Scenes & frames';

  @override
  String get mcpVerified =>
      'Connection verified. The assistant bridge read the project overview.';

  @override
  String get mcpDesktop =>
      'Ask “Describe my open MBSketch project.” If tools are missing, open MBSketch MCP Setup, select this assistant and restart it.';

  @override
  String get mcpTerminal => 'Terminal';

  @override
  String get mcpConnect => 'Choose an assistant';

  @override
  String get mcpSummary => 'Project overview';

  @override
  String get mcpSummaryDetails =>
      'Scene and selection IDs, counts, timing and canvas size.';

  @override
  String get mcpChoose => 'Permissions';

  @override
  String get mcpOff => 'Offline';

  @override
  String get mcpOnline => 'Ready';

  @override
  String get mcpStarting => 'Starting…';

  @override
  String get mcpProject => 'Current project';

  @override
  String get mcpClaude => 'Claude';

  @override
  String get mcpCursor => 'Cursor';

  @override
  String get mcpAsk => 'Ask before editing';

  @override
  String get mcpFull => 'Full access';

  @override
  String get mcpReadHint => 'Inspect scenes and frames without editing.';

  @override
  String get mcpAskHint =>
      'Review each change to timing, pen, strokes or hand.';

  @override
  String get mcpFullHint =>
      'Apply timing, pen, stroke and hand changes immediately with Undo.';

  @override
  String get mcpAdvanced => 'Advanced settings';

  @override
  String get mcpReview => 'Review drawing duration';

  @override
  String get mcpTiming => 'Project duration in seconds';

  @override
  String get mcpBefore => 'Before';

  @override
  String get mcpAfter => 'After';

  @override
  String get mcpReviewHint =>
      'Times are in seconds. Later layers may shift. This request expires in five minutes.';

  @override
  String get mcpWriteWarning =>
      'Local apps running as you may also request changes. Full access applies them without confirmation.';

  @override
  String get mcpPreviewTime => 'Preview at';

  @override
  String get mcpInkReview => 'Review pen and strokes';

  @override
  String get mcpHandReview => 'Change hand for all scenes';

  @override
  String get mcpTravel => 'Pen travel between strokes (artwork units)';

  @override
  String get mcpStrokeHint =>
      'Only the selected drawing changes. The request expires in five minutes.';

  @override
  String get mcpHandHint =>
      'The new hand applies to the whole project. The request expires in five minutes.';

  @override
  String get mcpRoute => 'Stroke order and direction';

  @override
  String get mcpClient => 'Codex';

  @override
  String get mcpEndpoint => 'Local endpoint';

  @override
  String get mcpStop => 'Disconnect';

  @override
  String get mcpReadOnly => 'Read only';

  @override
  String get mcpCopyFailed => 'Could not copy to the clipboard. Try again.';

  @override
  String get penInkStyle => 'Pen style';

  @override
  String get penInkStrength => 'Pressure strength';

  @override
  String get penInkClassic => 'Classic';

  @override
  String get penInkPencil => 'Pencil';

  @override
  String get penInkMarker => 'Marker';

  @override
  String get penInkBallpoint => 'Ballpoint';

  @override
  String get penInkBrush => 'Brush';

  @override
  String get retainPressureInk => 'Keep pen pressure after drawing';

  @override
  String get retainPressureInkHint =>
      'Keep variations in line width and ink opacity in guided writing and pen strokes.';
}
