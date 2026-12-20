// Preserve intentional ARB bidi isolation controls in generated translations.
// ignore_for_file: text_direction_code_point_in_literal

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Bring your ideas to life, one stroke at a time.'**
  String get bringIdeasLifeOneStrokeAtTime;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Build'**
  String get build;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'A workspace for visual storytelling'**
  String get workspaceVisualStorytelling;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Create whiteboard animations with drawings, text, scenes and audio. Preview your story and export it from one workspace.'**
  String
  get createWhiteboardAnimationsDrawingsTextScenesAudioPreviewStoryExportItOne;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Explore this release and the complete recorded history.'**
  String get exploreReleaseCompleteRecordedHistory;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get openSourceLicenses;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'MBSketch is licensed under AGPL-3.0. Some bundled assets also appear in OpenDoodler. See the third-party notices for attribution.'**
  String get mbsketchLicensedUnderAgpl30SomeBundledAssetsAlsoAppearOpen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Built with Flutter. Source notices are available in Open-source licenses.'**
  String get builtFlutterSourceNoticesAvailableOpenSourceLicenses;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Current release'**
  String get currentRelease;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Release archive'**
  String get releaseArchive;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'A record of what changed. Installing an older version requires its saved build or source revision.'**
  String
  get recordWhatChangedInstallingOlderVersionRequiresSavedBuildSourceRevision;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Installed release'**
  String get installedRelease;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'View changes'**
  String get viewChanges;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Version information is unavailable.'**
  String get versionInformationUnavailable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Release notes for the installed build are unavailable.'**
  String get releaseNotesInstalledBuildUnavailable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Release history is unavailable.'**
  String get releaseHistoryUnavailable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'An export save dialog is already open.'**
  String get exportSaveDialogAlreadyOpen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The temporary export is unavailable. Export again.'**
  String get temporaryExportUnavailableExportAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose a destination outside the temporary export.'**
  String get chooseDestinationOutsideTemporaryExport;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not save the export. Choose another destination and try again.'**
  String get couldNotSaveExportChooseAnotherDestinationTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'File saving is unavailable. Try again.'**
  String get fileSavingUnavailableTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the export. Try again or choose another format.'**
  String get couldNotCompleteExportTryAgainChooseAnotherFormat;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'MP4 does not preserve transparency. Choose ProRes 4444 MOV or PNG frames.'**
  String get mp4DoesNotPreserveTransparencyChooseProRes4444MovPngFrames;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Transparency requires ProRes 4444 or 4444 XQ.'**
  String get transparencyRequiresProRes44444444Xq;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saving export'**
  String get savingExport;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Export download started'**
  String get exportDownloadStarted;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Temporary export files could not be removed.'**
  String get temporaryExportFilesCouldNotRemoved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Export preferences could not be saved.'**
  String get exportPreferencesCouldNotSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid library rename recovery data.'**
  String get invalidLibraryRenameRecoveryData;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter six or eight HEX digits.'**
  String get enterSixEightHexDigits;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not load more graphics. Try again.'**
  String get couldNotLoadMoreGraphicsTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scene settings changed. Reopen this dialog to review the latest values.'**
  String get sceneSettingsChangedReopenDialogReviewLatestValues;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saved generation session'**
  String get savedGenerationSession;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Stage: {stage}'**
  String generationStageValue(Object stage);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Completed images: {images}. Review and planning requests: {turns}.'**
  String completedImagesReviewPlanningRequests(Object images, Object turns);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Resume saved generation'**
  String get resumeSavedGeneration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Start a new generation'**
  String get startNewGeneration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Diagnostic code: {code}'**
  String diagnosticCode(Object code);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Image generation'**
  String get imageGeneration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Checking the generated image'**
  String get checkingGeneratedImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Visual review'**
  String get visualReview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Repair planning'**
  String get repairPlanning;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preparing the reviewed image'**
  String get preparingReviewedImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saving the image candidate'**
  String get savingImageCandidate;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Checking and saving the generated image…'**
  String get checkingSavingGeneratedImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saving the reviewed image candidate…'**
  String get savingReviewedImageCandidate;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The generation connection was interrupted. The saved session can continue from its last completed stage.'**
  String
  get generationConnectionInterruptedSavedSessionCanContinueLastCompletedStage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The generation stage timed out. Completed images and reviews are saved; resume the session to continue.'**
  String
  get generationStageTimedOutCompletedImagesReviewsSavedResumeSessionContinue;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The generation account needs attention. Sign in again, then resume the saved session.'**
  String get generationAccountNeedsAttentionSignAgainThenResumeSavedSession;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The generation account limit was reached. Resume the saved session after the limit resets.'**
  String get generationAccountLimitReachedResumeSavedSessionAfterLimitResets;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The AI response is still invalid after automatic repair. The image and completed stages are saved; resume to retry this stage.'**
  String
  get aiResponseStillInvalidAfterAutomaticRepairImageCompletedStagesSavedResume;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The service rejected this generation request. Completed stages are saved. Check the model and request before starting again.'**
  String
  get serviceRejectedGenerationRequestCompletedStagesSavedCheckModelRequestBeforeStarting;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The image service returned an unreadable image. Completed session stages are saved.'**
  String get imageServiceReturnedUnreadableImageCompletedSessionStagesSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The generation session could not be saved. Check available storage and access, then retry. Approved artwork is unchanged.'**
  String
  get generationSessionCouldNotSavedCheckAvailableStorageAccessThenRetryApproved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The saved generation session is damaged. Start a new generation to preserve it separately and retry. Approved artwork is unchanged.'**
  String
  get savedGenerationSessionDamagedStartNewGenerationPreserveItSeparatelyRetryApproved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The scene, references, account or model changed. Start a new generation; the previous session cannot replace the changed artwork.'**
  String
  get sceneReferencesAccountModelChangedStartNewGenerationPreviousSessionCannotReplace;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This generation session is already active in another window. Wait for it to finish or stop it there.'**
  String get generationSessionAlreadyActiveAnotherWindowWaitItFinishStopItThere;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The saved generation session reached its request limit. Completed work is preserved; start a new generation explicitly to try again.'**
  String
  get savedGenerationSessionReachedRequestLimitCompletedWorkPreservedStartNewGeneration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generation stopped. The saved session can continue from its last completed stage.'**
  String get generationStoppedSavedSessionCanContinueLastCompletedStage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic repair could not resolve all visual differences. The images and review history are saved.'**
  String
  get automaticRepairCouldNotResolveAllVisualDifferencesImagesReviewHistorySaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This generation stage failed unexpectedly. Its diagnostic code and completed session stages are saved.'**
  String
  get generationStageFailedUnexpectedlyDiagnosticCodeCompletedSessionStagesSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Independent animation could not be verified. Completed preparation is saved; retry to continue. Approved artwork is unchanged.'**
  String
  get independentAnimationCouldNotVerifiedCompletedPreparationSavedRetryContinueApprovedArtwork;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The connectors cannot be separated safely from this artwork. The original is unchanged.'**
  String get connectorsCannotSeparatedSafelyArtworkOriginalUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not separate the artwork. The original is unchanged; retry the analysis.'**
  String get couldNotSeparateArtworkOriginalUnchangedRetryAnalysis;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select one reference artwork to separate its connectors.'**
  String get selectOneReferenceArtworkSeparateConnectors;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Review independent element timing'**
  String get reviewIndependentElementTiming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The project changed. Reopen artwork separation.'**
  String get projectChangedReopenArtworkSeparation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Separate elements for independent timing'**
  String get separateElementsIndependentTiming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Extract each arrow into its own element using the original pixels. Review before applying; Undo restores the original.'**
  String
  get extractEachArrowIntoOwnElementUsingOriginalPixelsReviewBeforeApplying;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Analyze element separation'**
  String get analyzeElementSeparation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Apply separation'**
  String get applySeparation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Connections are added as separate editable elements when preparing the scene.'**
  String get connectionsAddedAsSeparateEditableElementsWhenPreparingScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Separating complete subjects…'**
  String get separatingCompleteSubjects;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reviewing independent source elements…'**
  String get reviewingIndependentSourceElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Converting completed elements…'**
  String get convertingCompletedElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preparing independent native connectors…'**
  String get preparingIndependentNativeConnectors;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Correcting the isolated scene draft…'**
  String get correctingIsolatedSceneDraft;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reviewing the connected scene…'**
  String get reviewingConnectedScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Manual source regions are preserved. Independent animation needs a reviewed new arrangement before this scene can be added.'**
  String
  get manualSourceRegionsPreservedIndependentAnimationNeedsReviewedNewArrangementBeforeScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultLabel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Loading default style…'**
  String get loadingDefaultStyle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Built-in style · {count} references'**
  String builtStyleReferences(Object count);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Customize a copy'**
  String get customizeCopy;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Copy of {name}'**
  String copyOfName(Object name);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not load the built-in style. Your saved profiles are still available.'**
  String get couldNotLoadBuiltStyleSavedProfilesStillAvailable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add reference images to this profile before using it for image generation.'**
  String get addReferenceImagesProfileBeforeUsingItImageGeneration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'AI reference profiles use image artwork. Choose a single reference to enable technical teaching layouts.'**
  String
  get aiReferenceProfilesUseImageArtworkChooseSingleReferenceEnableTechnicalTeaching;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Design profiles'**
  String get designProfiles;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Profiles include fonts, drawing style and AI reference images. Using a profile affects the next plan; existing artwork and manual edits stay unchanged.'**
  String
  get profilesIncludeFontsDrawingStyleAiReferenceImagesUsingProfileAffectsNext;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not load or save profiles. Your saved catalog was kept.'**
  String get couldNotLoadSaveProfilesSavedCatalogKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'New profile'**
  String get newProfile;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save current design as profile'**
  String get saveCurrentDesignAsProfile;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Edit design profile'**
  String get editDesignProfile;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Profile name'**
  String get profileName;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'AI drawing direction'**
  String get aiDrawingDirection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reference images guide illustration style, not subjects or wording. Vector drawing preserves editable paths; texture requires image generation.'**
  String
  get referenceImagesGuideIllustrationStyleNotSubjectsWordingVectorDrawingPreservesEditable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'What to follow from this reference'**
  String get whatFollowReference;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add AI reference image'**
  String get addAiReferenceImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not save or validate the profile. Your edits are kept. Check the name, images and storage, then retry.'**
  String get couldNotSaveValidateProfileEditsKeptCheckNameImagesStorageThen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Clear next-plan profile'**
  String get clearNextPlanProfile;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Profile selected for the next plan. Existing artwork and manual edits are unchanged.'**
  String get profileSelectedNextPlanExistingArtworkManualEditsUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This AI connection cannot send multiple reference images. Your saved work is unchanged.'**
  String get aiConnectionCannotSendMultipleReferenceImagesSavedWorkUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saved preparation does not match the current operation context. It was kept. Restore the matching input or start a new operation explicitly.'**
  String
  get savedPreparationDoesNotMatchCurrentOperationContextItKeptRestoreMatching;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Restoring pending preparation for review…'**
  String get restoringPendingPreparationReview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generation stopped at the operation budget. Reserved requests remain counted, including cancelled or uncertain requests.'**
  String
  get generationStoppedAtOperationBudgetReservedRequestsRemainCountedIncludingCancelledUncertain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The current scene plan cannot finish within the remaining operation budget. Planning requests are already counted. No new request was sent at this checkpoint.'**
  String
  get currentScenePlanCannotFinishWithinRemainingOperationBudgetPlanningRequestsAlready;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The operation budget could not be verified. No new generation request was sent.'**
  String get operationBudgetCouldNotVerifiedNoNewGenerationRequestSent;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The account, model or operation input changed. Start a new operation explicitly before continuing; previous requests remain counted.'**
  String
  get accountModelOperationInputChangedStartNewOperationExplicitlyBeforeContinuingPrevious;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Operation request limits'**
  String get operationRequestLimits;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Text and vision requests'**
  String get textVisionRequests;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Image requests'**
  String get imageRequests;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter valid whole request limits.'**
  String get enterValidWholeRequestLimits;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Start new operation'**
  String get startNewOperation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Limits count generation requests, not money or tokens. Failures, cancellations and uncertain results remain counted. Raising a limit authorizes more requests for this operation.'**
  String
  get limitsCountGenerationRequestsNotMoneyTokensFailuresCancellationsUncertainResultsRemain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Operation requests: text {text}/{textLimit}, images {images}/{imageLimit}'**
  String operationRequestsTextImages(
    Object text,
    Object textLimit,
    Object images,
    Object imageLimit,
  );

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'A new operation starts on the next request. Previous reservations remain in history.'**
  String get newOperationStartsOnNextRequestPreviousReservationsRemainHistory;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Planning uses requests too. The scene structure and request minimum are unknown until planning finishes; retries and repairs may need more.'**
  String
  get planningUsesRequestsTooSceneStructureRequestMinimumUnknownUntilPlanningFinishes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Minimum remaining: {minimum} text requests; {illustrated} if unknown boards need illustrations. Known images: {images}. Retries and repairs are additional.'**
  String
  minimumRemainingTextRequestsIfUnknownBoardsNeedIllustrationsKnownImagesRetries(
    Object minimum,
    Object illustrated,
    Object images,
  );

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Technical scenes already contain editable elements. Image boards are separated and converted as needed. Completed work is reused.'**
  String
  get technicalScenesAlreadyContainEditableElementsImageBoardsSeparatedConvertedAsNeeded;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The selected code font does not cover every character.'**
  String get selectedCodeFontDoesNotCoverEveryCharacter;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'New videos reuse Visual Reference Studio. Technical scenes keep code and labels editable; illustrated scenes use your visual reference. Attached audio controls scene timing.'**
  String
  get newVideosReuseVisualReferenceStudioTechnicalScenesKeepCodeLabelsEditable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approve technical scene'**
  String get approveTechnicalScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Technical scene — code and elements remain editable.'**
  String get technicalSceneCodeElementsRemainEditable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use technical teaching styles for new scenes'**
  String get useTechnicalTeachingStylesNewScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Configuration files, Dart code, device screens and diagnostics use editable text. Existing approved artwork is kept.'**
  String
  get configurationFilesDartCodeDeviceScreensDiagnosticsUseEditableTextExistingApproved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Each scene is composed and approved independently, then added in order.'**
  String get eachSceneComposedApprovedIndependentlyThenAddedOrder;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare a readable technical scene. Saved artwork is unchanged.'**
  String get couldNotPrepareReadableTechnicalSceneSavedArtworkUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Native technical artwork needs review.'**
  String get nativeTechnicalArtworkNeedsReview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Technical teaching styles currently require a 16:9 canvas.'**
  String get technicalTeachingStylesCurrentlyRequire169Canvas;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Technical layout cannot fall back to image lettering'**
  String get technicalLayoutCannotFallBackImageLettering;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic plan contains an invalid board role. Use overview or detail.'**
  String get automaticPlanContainsInvalidBoardRoleUseOverviewDetail;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic plan needs at least one board.'**
  String get automaticPlanNeedsAtLeastOneBoard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic plan repeats a board key. Give each distinct board a unique key.'**
  String get automaticPlanRepeatsBoardKeyGiveEachDistinctBoardUniqueKey;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic plan refers to an unknown board. Use a declared board key.'**
  String get automaticPlanRefersUnknownBoardUseDeclaredBoardKey;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic plan contains an unused board. Include it in the narration or remove it.'**
  String get automaticPlanContainsUnusedBoardIncludeItNarrationRemoveIt;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic plan has multiple overview boards. Reuse one overview board key throughout the lesson.'**
  String
  get automaticPlanHasMultipleOverviewBoardsReuseOneOverviewBoardKeyThroughout;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic plan needs one shared overview board for multiple detail topics.'**
  String get automaticPlanNeedsOneSharedOverviewBoardMultipleDetailTopics;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic plan must begin on the shared overview board.'**
  String get automaticPlanMustBeginOnSharedOverviewBoard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic plan switches detail topics without returning to the shared overview. Assign a spoken transition to that overview before the next detail board.'**
  String
  get automaticPlanSwitchesDetailTopicsWithoutReturningSharedOverviewAssignSpokenTransition;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save an original backup, then rebuild narration timing and replace old drawings and cameras between the first and last chosen recordings. Keep outside scenes and source audio; locked or hidden drawings stay protected.'**
  String
  get saveOriginalBackupThenRebuildNarrationTimingReplaceOldDrawingsCamerasBetween;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Checking generated artwork integrity…'**
  String get checkingGeneratedArtworkIntegrity;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Connecting the illustrated teaching units…'**
  String get connectingIllustratedTeachingUnits;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reviewing the connected illustration…'**
  String get reviewingConnectedIllustration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The connected illustration needs a visual review. The original project was kept.'**
  String get connectedIllustrationNeedsVisualReviewOriginalProjectKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid automatic illustration relationships.'**
  String get invalidAutomaticIllustrationRelationships;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Artwork preparation lost visible details. The original project was kept.'**
  String get artworkPreparationLostVisibleDetailsOriginalProjectKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid artwork comparison.'**
  String get invalidArtworkComparison;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generated artwork cannot be animated as independent complete elements. The original project was kept.'**
  String
  get generatedArtworkCannotAnimatedAsIndependentCompleteElementsOriginalProjectKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the artwork integrity review. The original project was kept.'**
  String get couldNotCompleteArtworkIntegrityReviewOriginalProjectKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Refining complete scene elements without redrawing…'**
  String get refiningCompleteSceneElementsWithoutRedrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reusing reviewed scene preparation…'**
  String get reusingReviewedScenePreparation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saving reviewed scene preparation…'**
  String get savingReviewedScenePreparation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Separated artwork lost visible details. The approved board was kept intact for pen drawing; its parts are not individually animated.'**
  String
  get separatedArtworkLostVisibleDetailsApprovedBoardKeptIntactPenDrawingParts;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose narration scenes in timeline order. Regular creation keeps existing timing. Direct from audio saves an original backup and replaces the range from the first to last chosen recording, including silent drawings and cameras between them. Scenes outside that range are preserved.'**
  String
  get chooseNarrationScenesTimelineOrderRegularCreationKeepsExistingTimingDirectAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project audio selected. Direct from audio backs up the original and rebuilds the range between chosen recordings, replacing silent drawings and cameras inside it. Regular creation keeps existing scene timing.'**
  String
  get projectAudioSelectedDirectAudioBacksUpOriginalRebuildsRangeBetweenChosen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Direct from audio'**
  String get directAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic direction could not route every required arrow safely between scene elements. The original project and manual edits were kept.'**
  String
  get automaticDirectionCouldNotRouteEveryRequiredArrowSafelyBetweenSceneElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The connector has no safe route around the artwork. The change was not applied.'**
  String get connectorHasNoSafeRouteAroundArtworkChangeNotApplied;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic direction stopped before rebuilding the project. The original project was kept.'**
  String
  get automaticDirectionStoppedBeforeRebuildingProjectOriginalProjectKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Keep automatic visual direction within 2000 characters.'**
  String get keepAutomaticVisualDirectionWithin2000Characters;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatically direct the selected audio: back up the original, rebuild scene timing and connected reference-style boards, preserve the original voice and review the result.'**
  String
  get automaticallyDirectSelectedAudioBackUpOriginalRebuildSceneTimingConnectedReference;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Rebuild the chosen narration scenes and their timing after saving an original backup. Keep source audio; remove old placement gaps. Locked or hidden artwork stays protected.'**
  String
  get rebuildChosenNarrationScenesTheirTimingAfterSavingOriginalBackupKeepSource;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic direction needs audio, a style reference and original-project backup support.'**
  String
  get automaticDirectionNeedsAudioStyleReferenceOriginalProjectBackupSupport;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Attach narration before automatic direction.'**
  String get attachNarrationBeforeAutomaticDirection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic direction cannot replace unselected audio. Select the narration scenes in this range or choose a smaller range.'**
  String
  get automaticDirectionCannotReplaceUnselectedAudioSelectNarrationScenesRangeChooseSmaller;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saving the original project before automatic direction…'**
  String get savingOriginalProjectBeforeAutomaticDirection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Planning connected scenes from the recording…'**
  String get planningConnectedScenesRecording;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid automatic direction plan.'**
  String get invalidAutomaticDirectionPlan;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid transcript correction.'**
  String get invalidTranscriptCorrection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'New videos use Visual Reference Studio to compose complete scenes, separate elements and synchronize attached audio. Lettering inside generated artwork is part of the drawing. Existing element revisions preserve native text.'**
  String
  get newVideosUseVisualReferenceStudioComposeCompleteScenesSeparateElementsSynchronize;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Planning visual scenes from narration…'**
  String get planningVisualScenesNarration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generating complete visual scenes…'**
  String get generatingCompleteVisualScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Separating visual scene elements…'**
  String get separatingVisualSceneElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preparing visual scene elements…'**
  String get preparingVisualSceneElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Visual scene production is unavailable. No artwork was changed.'**
  String get visualSceneProductionUnavailableNoArtworkChanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Visual scene preparation needs review.'**
  String get visualScenePreparationNeedsReview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reference texture is applied to individual illustrations. Text stays editable. Images retain the element entrance settings; request vector artwork if you prefer pen strokes.'**
  String
  get referenceTextureAppliedIndividualIllustrationsTextStaysEditableImagesRetainElementEntrance;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generating reference-style artwork. This may take several minutes; you can stop.'**
  String get generatingReferenceStyleArtworkMayTakeSeveralMinutesYouCanStop;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic visual review stopped at its limit. Completed edits remain undoable. Review the preview and send a specific follow-up for remaining issues.'**
  String
  get automaticVisualReviewStoppedAtLimitCompletedEditsRemainUndoableReviewPreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The director response timed out. Completed edits remain undoable. Retry with a specific request; do not recreate completed scenes.'**
  String
  get directorResponseTimedOutCompletedEditsRemainUndoableRetrySpecificRequestDo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reviewing the drawing against every design reference…'**
  String get reviewingDrawingAgainstEveryDesignReference;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Correcting the drawing automatically using the visual review…'**
  String get correctingDrawingAutomaticallyUsingVisualReview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Replanning the drawing automatically to resolve repeated visual differences…'**
  String get replanningDrawingAutomaticallyResolveRepeatedVisualDifferences;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic correction and replanning could not resolve the remaining visual differences. Saved artwork is unchanged.'**
  String
  get automaticCorrectionReplanningCouldNotResolveRemainingVisualDifferencesSavedArtworkUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generation stopped. Saved artwork is unchanged.'**
  String get generationStoppedSavedArtworkUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The image still differs from the design references after visual review. Saved artwork is unchanged. Refine the profile or scene brief and retry.'**
  String
  get imageStillDiffersDesignReferencesAfterVisualReviewSavedArtworkUnchangedRefine;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Visual review of the design references is unavailable. Saved artwork is unchanged. Use a connection that supports multiple images.'**
  String
  get visualReviewDesignReferencesUnavailableSavedArtworkUnchangedUseConnectionSupportsMultiple;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reference-style image generation is unavailable. No artwork was changed. Choose vector artwork explicitly or retry with image generation available.'**
  String
  get referenceStyleImageGenerationUnavailableNoArtworkChangedChooseVectorArtworkExplicitly;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Artwork generation timed out. No candidate artwork was committed. Retry or stop the request.'**
  String
  get artworkGenerationTimedOutNoCandidateArtworkCommittedRetryStopRequest;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Attach image'**
  String get attachImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Edit scope'**
  String get editScope;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Elements named or shown in your request'**
  String get elementsNamedShownRequest;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Selected elements only'**
  String get selectedElementsOnly;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Current scene'**
  String get currentScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Target screenshot'**
  String get targetScreenshot;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Style reference'**
  String get styleReference;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Attach target screenshot'**
  String get attachTargetScreenshot;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Attach style reference'**
  String get attachStyleReference;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preparing reference image…'**
  String get preparingReferenceImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Revising the requested artwork…'**
  String get revisingRequestedArtwork;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not attach the image. Use a PNG or JPEG up to 10 MB with a visual model.'**
  String get couldNotAttachImageUsePngJpegUp10MbVisualModel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The project or canvas changed. Reopen the video director.'**
  String get projectCanvasChangedReopenVideoDirector;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Download speech model (574 MB)'**
  String get downloadSpeechModel574Mb;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Downloading the speech model…'**
  String get downloadingSpeechModel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get reconnect;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get stopping;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video preview'**
  String get videoPreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Discuss'**
  String get discuss;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Create and edit'**
  String get createEdit;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Revising the selected drawing…'**
  String get revisingSelectedDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video director'**
  String get videoDirector;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Thinking about your video…'**
  String get thinkingAboutVideo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Planning complete scenes…'**
  String get planningCompleteScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generating scene drawings…'**
  String get generatingSceneDrawings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Synchronizing drawings with the recording…'**
  String get synchronizingDrawingsRecording;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Applying scene edits…'**
  String get applyingSceneEdits;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Rendering a review frame…'**
  String get renderingReviewFrame;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saving the project…'**
  String get savingProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose export settings and destination'**
  String get chooseExportSettingsDestination;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reviewing the result…'**
  String get reviewingResult;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the director conversation.'**
  String get couldNotRestoreDirectorConversation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter a request or script within the allowed length.'**
  String get enterRequestScriptWithinAllowedLength;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The director reached the step limit. Review the project and continue the conversation.'**
  String get directorReachedStepLimitReviewProjectContinueConversation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The project changed. Send your request again to use the current project.'**
  String get projectChangedSendRequestAgainUseCurrentProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The director returned an invalid operation. Completed edits remain undoable.'**
  String get directorReturnedInvalidOperationCompletedEditsRemainUndoable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the director request. Completed edits remain undoable.'**
  String get couldNotCompleteDirectorRequestCompletedEditsRemainUndoable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Transcribing the recording…'**
  String get transcribingRecording;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not analyze the recording. Check the speech model and audio file.'**
  String get couldNotAnalyzeRecordingCheckSpeechModelAudioFile;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Describe your video, paste a script, or attach a recording. Discuss the direction and ask the director to create it. Changes can be undone in the editor.'**
  String
  get describeVideoPasteScriptAttachRecordingDiscussDirectionAskDirectorCreateIt;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Review the transcript before creating scenes.'**
  String get reviewTranscriptBeforeCreatingScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Remove recording'**
  String get removeRecording;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Message or video script'**
  String get messageVideoScript;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Attach recording'**
  String get attachRecording;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use project audio'**
  String get useProjectAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project narration'**
  String get projectNarration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reading project narration…'**
  String get readingProjectNarration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Transcribing project narration…'**
  String get transcribingProjectNarration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose narration scenes in timeline order. Creating the video replaces their drawings in one Undo step; audio, cameras and scene timing stay unchanged. Unselected scenes are preserved.'**
  String
  get chooseNarrationScenesTimelineOrderCreatingVideoReplacesTheirDrawingsOneUndo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'No audible narration was found in the project. Add audio to a scene first.'**
  String get noAudibleNarrationFoundProjectAddAudioSceneFirst;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use selected audio'**
  String get useSelectedAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project audio selected. Creating replaces drawings in the chosen scenes; audio and timeline stay unchanged.'**
  String
  get projectAudioSelectedCreatingReplacesDrawingsChosenScenesAudioTimelineStayUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project audio changed. Choose the project audio again.'**
  String get projectAudioChangedChooseProjectAudioAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not analyze project narration. Check the selected clips and speech model.'**
  String get couldNotAnalyzeProjectNarrationCheckSelectedClipsSpeechModel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one narration scene.'**
  String get chooseAtLeastOneNarrationScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project narration needs a valid transcript.'**
  String get projectNarrationNeedsValidTranscript;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Selected scenes contain locked or hidden drawings. Unlock or show them before replacing the drawings.'**
  String
  get selectedScenesContainLockedHiddenDrawingsUnlockShowThemBeforeReplacingDrawings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generated drawings would change the project timing. No scenes were changed.'**
  String get generatedDrawingsWouldChangeProjectTimingNoScenesWereChanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project narration needs one complete board per selected scene. No scenes were changed.'**
  String get projectNarrationNeedsOneCompleteBoardPerSelectedSceneNoScenesWere;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Attach a style reference before generating project scenes in reference-image mode.'**
  String
  get attachStyleReferenceBeforeGeneratingProjectScenesReferenceImageMode;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pen tip X (%)'**
  String get penTipX;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pen tip Y (%)'**
  String get penTipY;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter a percentage from 0 to 100.'**
  String get enterPercentage0100;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Adjust imported hand'**
  String get adjustImportedHand;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Click the pen tip in the image to align it with the drawing.'**
  String get clickPenTipImageAlignItDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pen tip alignment'**
  String get penTipAlignment;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Imported hand size'**
  String get importedHandSize;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reset hand alignment'**
  String get resetHandAlignment;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing & hand'**
  String get drawingHand;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Import custom hand PNG'**
  String get importCustomHandPng;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not import the drawing hand. Choose a valid PNG image.'**
  String get couldNotImportDrawingHandChooseValidPngImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing settings changed. Reopen this dialog.'**
  String get drawingSettingsChangedReopenDialog;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video tools are missing from this build. Use the complete macOS application.'**
  String get videoToolsMissingBuildUseCompleteMacOsApplication;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save portable copy'**
  String get savePortableCopy;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Open video document or portable folder'**
  String get openVideoDocumentPortableFolder;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video package'**
  String get videoPackage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Copies the video, drawings and audio into one movable folder. Your original save location stays unchanged.'**
  String
  get copiesVideoDrawingsAudioIntoOneMovableFolderOriginalSaveLocationStays;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get folderName;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use a short folder name without slashes or reserved characters.'**
  String get useShortFolderNameWithoutSlashesReservedCharacters;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Cancelling copy…'**
  String get cancellingCopy;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The copy could not be saved. Choose another folder or name; existing files are unchanged.'**
  String get copyCouldNotSavedChooseAnotherFolderNameExistingFilesUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Copy cancelled.'**
  String get copyCancelled;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Portable copy saved. Open its folder to resume on another location.'**
  String get portableCopySavedOpenFolderResumeOnAnotherLocation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose folder and save copy'**
  String get chooseFolderSaveCopy;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add a library annotation'**
  String get addLibraryAnnotation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add annotation'**
  String get addAnnotation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose another graphic'**
  String get chooseAnotherGraphic;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw a box where this annotation should appear. Its proportions are preserved.'**
  String get drawBoxWhereAnnotationShouldAppearProportionsPreserved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The video changed. Reopen library insertion.'**
  String get videoChangedReopenLibraryInsertion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Library artwork could not be prepared.'**
  String get libraryArtworkCouldNotPrepared;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video audio'**
  String get videoAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing sound clips cannot overlap.'**
  String get drawingSoundClipsCannotOverlap;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Play only while the pen draws'**
  String get playOnlyWhilePenDraws;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Silences this clip after drawing completes or when tracking is lost.'**
  String get silencesClipAfterDrawingCompletesWhenTrackingLost;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Original video audio'**
  String get originalVideoAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This video has no original audio.'**
  String get videoHasNoOriginalAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add audio'**
  String get addAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio position (seconds)'**
  String get audioPositionSeconds;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio position must be within the video.'**
  String get audioPositionMustWithinVideo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio extends beyond the source video.'**
  String get audioExtendsBeyondSourceVideo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The video or audio changed. Reopen audio editing.'**
  String get videoAudioChangedReopenAudioEditing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Correct target on this frame'**
  String get correctTargetOnFrame;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw a box around the same target on the paused frame. Only this frame is corrected; reanalyse from here to update the following interval.'**
  String get drawBoxAroundSameTargetOnPausedFrameOnlyFrameCorrectedReanalyse;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video annotation'**
  String get videoAnnotation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Import a video, pause on a target, then draw and review tracking.'**
  String get importVideoPauseOnTargetThenDrawReviewTracking;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose a video file.'**
  String get chooseVideoFile;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Checking video frames and source identity…'**
  String get checkingVideoFramesSourceIdentity;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Close this workspace and retry importing the video.'**
  String get closeWorkspaceRetryImportingVideo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Import video'**
  String get importVideo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'End (s)'**
  String get endS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Only this interval is analysed. Manual corrections and other intervals are preserved.'**
  String get onlyIntervalAnalysedManualCorrectionsOtherIntervalsPreserved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Valid tracking frames: {valid} / {total}'**
  String validTrackingFrames(Object valid, Object total);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Tracking could not be prepared. Check the selected interval and retry.'**
  String get trackingCouldNotPreparedCheckSelectedIntervalRetry;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The target or video changed. Reopen tracking review.'**
  String get targetVideoChangedReopenTrackingReview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Analyse interval'**
  String get analyseInterval;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select tracking target'**
  String get selectTrackingTarget;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw a box around the target. Set the content area to exclude fixed toolbars.'**
  String get drawBoxAroundTargetSetContentAreaExcludeFixedToolbars;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Tracking target'**
  String get trackingTarget;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Content area'**
  String get contentArea;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pause on the selected frame to continue.'**
  String get pauseOnSelectedFrameContinue;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select a larger target area.'**
  String get selectLargerTargetArea;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The content area must contain the target.'**
  String get contentAreaMustContainTarget;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Review tracking'**
  String get reviewTracking;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Review saved tracking'**
  String get reviewSavedTracking;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Annotation timing'**
  String get annotationTiming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Annotation properties'**
  String get annotationProperties;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Annotation position and size'**
  String get annotationPositionSize;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Delete annotation'**
  String get deleteAnnotation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive size.'**
  String get enterPositiveSize;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Position is measured in source video pixels.'**
  String get positionMeasuredSourceVideoPixels;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Position is measured in the tracking target anchor. It follows the saved tracking path.'**
  String get positionMeasuredTrackingTargetAnchorItFollowsSavedTrackingPath;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing duration (s)'**
  String get drawingDurationS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter a non-negative duration.'**
  String get enterNonNegativeDuration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive drawing duration.'**
  String get enterPositiveDrawingDuration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The annotation or video changed. Reopen its properties.'**
  String get annotationVideoChangedReopenProperties;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Timing changes are applied together. Cancel keeps the document unchanged.'**
  String get timingChangesAppliedTogetherCancelKeepsDocumentUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video could not be prepared.'**
  String get videoCouldNotPrepared;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pause the video successfully before editing audio.'**
  String get pauseVideoSuccessfullyBeforeEditingAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pause the video successfully before exporting.'**
  String get pauseVideoSuccessfullyBeforeExporting;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Export MP4'**
  String get exportMp4;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Cancelling export…'**
  String get cancellingExport;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video saved.'**
  String get videoSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Export cancelled.'**
  String get exportCancelled;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video export could not be completed.'**
  String get videoExportCouldNotCompleted;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The video was saved, but temporary resources could not be released.'**
  String get videoSavedButTemporaryResourcesCouldNotReleased;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Review annotation timing conflicts before exporting.'**
  String get reviewAnnotationTimingConflictsBeforeExporting;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Previous video frame'**
  String get previousVideoFrame;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Next video frame'**
  String get nextVideoFrame;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video position'**
  String get videoPosition;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'After drawing'**
  String get afterDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Exit {start}s → {end}s'**
  String exitSS(Object start, Object end);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Element behavior'**
  String get elementBehavior;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Keep visible'**
  String get keepVisible;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Disappear after drawing'**
  String get disappearAfterDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Keep visible after drawing (s)'**
  String get keepVisibleAfterDrawingS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Exit animation'**
  String get exitAnimation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Fade out'**
  String get fadeOut;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Shrink out'**
  String get shrinkOut;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Slide out'**
  String get slideOut;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Exit direction'**
  String get exitDirection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get left;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get right;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Up'**
  String get up;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Down'**
  String get down;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Exit duration (s)'**
  String get exitDurationS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Exit starts after drawing completes and the chosen hold. Scene and audio timing stay unchanged.'**
  String
  get exitStartsAfterDrawingCompletesChosenHoldSceneAudioTimingStayUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Hold must be 0–3600 seconds; exit duration must be 0–10 seconds.'**
  String get holdMust03600SecondsExitDurationMust010Seconds;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preparing preview…'**
  String get preparingPreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview exit'**
  String get previewExit;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview could not be prepared. Retry or reopen this draft.'**
  String get previewCouldNotPreparedRetryReopenDraft;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The scene changed. Reopen this draft before applying.'**
  String get sceneChangedReopenDraftBeforeApplying;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview time {time}s'**
  String previewTimeS(Object time);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Exit exceeds the scene end. Increase scene hold or shorten this behavior to see the full exit.'**
  String get exitExceedsSceneEndIncreaseSceneHoldShortenBehaviorSeeFullExit;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Applies to selected unlocked elements. Cancel leaves the project unchanged.'**
  String get appliesSelectedUnlockedElementsCancelLeavesProjectUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw {duration}s · wait {delay}s'**
  String drawSWaitS(Object duration, Object delay);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enlarge element'**
  String get enlargeElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Show on board'**
  String get showOnBoard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select an element to inspect.'**
  String get selectElementInspect;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Batch edit'**
  String get batchEdit;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Element properties'**
  String get elementProperties;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Inspect one element'**
  String get inspectOneElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Entire selection'**
  String get entireSelection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Timing'**
  String get timing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get position;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview element drawing'**
  String get previewElementDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This artwork keeps its original appearance.'**
  String get artworkKeepsOriginalAppearance;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Starts at {time}'**
  String startsAt(Object time);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Mixed values'**
  String get mixedValues;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Inspect one element to edit its appearance.'**
  String get inspectOneElementEditAppearance;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add offset'**
  String get addOffset;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Set value'**
  String get setValue;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Adjustment'**
  String get adjustment;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter a finite number.'**
  String get enterFiniteNumber;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid drawing position.'**
  String get enterValidDrawingPosition;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'More layer actions'**
  String get moreLayerActions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Apply to selection'**
  String get applySelection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Only selected elements change.'**
  String get onlySelectedElementsChange;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose a destination.'**
  String get chooseDestination;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Move {count} elements'**
  String moveElements(Object count);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose a destination. Internal order is preserved.'**
  String get chooseDestinationInternalOrderPreserved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Relative to an element'**
  String get relativeElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Position in order'**
  String get positionOrder;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reference element'**
  String get referenceElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Search by name or thumbnail…'**
  String get searchByNameThumbnail;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'New position'**
  String get newPosition;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw before element'**
  String get drawBeforeElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw after element'**
  String get drawAfterElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing position'**
  String get drawingPosition;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw first'**
  String get drawFirst;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw last'**
  String get drawLast;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing order preview'**
  String get drawingOrderPreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reordering changes drawing timing and overlap.'**
  String get reorderingChangesDrawingTimingOverlap;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Apply move'**
  String get applyMove;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Filter layers'**
  String get filterLayers;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'All layers'**
  String get allLayers;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Selected layers only'**
  String get selectedLayersOnly;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Search elements…'**
  String get searchElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Top layers draw last.'**
  String get topLayersDrawLast;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Clear filters to drag layers.'**
  String get clearFiltersDragLayers;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Move selection'**
  String get moveSelection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video format'**
  String get videoFormat;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get size;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Editing & audio'**
  String get editingAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Set up your video and board appearance before export.'**
  String get setUpVideoBoardAppearanceBeforeExport;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video and board'**
  String get videoBoard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing and pen'**
  String get drawingPen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Watermark'**
  String get watermark;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project name'**
  String get projectName;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Board preview'**
  String get boardPreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Board background'**
  String get boardBackground;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Changes appear here before applying.'**
  String get changesAppearHereBeforeApplying;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get resolution;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Frames'**
  String get frames;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get background;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Restore defaults'**
  String get restoreDefaults;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Landscape'**
  String get landscape;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Portrait'**
  String get portrait;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Custom size'**
  String get customSize;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get viewAll;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get paper;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Frame rate'**
  String get frameRate;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Resolution changes keep drawing coordinates.'**
  String get resolutionChangesKeepDrawingCoordinates;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project settings changed. Reopen this dialog to review the latest values.'**
  String get projectSettingsChangedReopenDialogReviewLatestValues;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Even dimensions: 64–8192; max 33.5 MP'**
  String get evenDimensions648192Max335Mp;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use HH:MM:SS:FF within the selected rate'**
  String get useHhMmSsFfWithinSelectedRate;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose ProRes 4444 or 4444 XQ for transparency.'**
  String get chooseProRes44444444XqTransparency;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'MOV codec'**
  String get movCodec;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio channels'**
  String get audioChannels;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio sample rate'**
  String get audioSampleRate;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get mono;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Stereo'**
  String get stereo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Starting timecode · NDF · MOV'**
  String get startingTimecodeNdfMov;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'MOV: Rec.709 SDR · MP4: H.264. ProRes does not add HDR or source bit depth.'**
  String get movRec709SdrMp4H264ProResDoesNotAdd;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Progressive, square pixels. Interlaced, anamorphic, HDR, 360° and stereoscopic projects are not supported.'**
  String
  get progressiveSquarePixelsInterlacedAnamorphicHdr360StereoscopicProjectsNotSupported;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Keep narration at a consistent listening level across scenes.'**
  String get keepNarrationAtConsistentListeningLevelAcrossScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose recordings'**
  String get chooseRecordings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Selected: {count} of {total}'**
  String selected(Object count, Object total);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose the listening level'**
  String get chooseListeningLevel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use a target level, or match a recording that already sounds right.'**
  String get useTargetLevelMatchRecordingAlreadySoundsRight;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Match narration to'**
  String get matchNarration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Set a target level'**
  String get setTargetLevel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'LUFS measures listening loudness. More negative values are quieter; -16 is the starting target.'**
  String
  get lufsMeasuresListeningLoudnessMoreNegativeValuesQuieter16StartingTarget;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The reference recording sets the level. It is only changed if selected.'**
  String get referenceRecordingSetsLevelItOnlyChangedIfSelected;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Listen and review'**
  String get listenReview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'After measuring, compare the original and prepared audio in the recording list.'**
  String get afterMeasuringCompareOriginalPreparedAudioRecordingList;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Prepared changes: {changed} · Kept unchanged: {unchanged}'**
  String preparedChangesKeptUnchanged(Object changed, Object unchanged);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'What changes and what stays?'**
  String get whatChangesWhatStays;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Only selected narration is leveled. Music, pencil audio, timing and trims are preserved.'**
  String get onlySelectedNarrationLeveledMusicPencilAudioTimingTrimsPreserved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preparing audio. You can cancel without changing the project.'**
  String get preparingAudioYouCanCancelWithoutChangingProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select at least one recording to continue.'**
  String get selectAtLeastOneRecordingContinue;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Measure the selected recordings to preview the changes.'**
  String get measureSelectedRecordingsPreviewChanges;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Listen to the comparison, then confirm your review to apply.'**
  String get listenComparisonThenConfirmReviewApply;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Ready to apply. You can undo all changes in one step.'**
  String get readyApplyYouCanUndoAllChangesOneStep;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'No measurable loudness; recording retained.'**
  String get noMeasurableLoudnessRecordingRetained;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Match added narration to a target level or a reference recording.'**
  String get matchAddedNarrationTargetLevelReferenceRecording;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unify narration loudness'**
  String get unifyNarrationLoudness;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select narration across scenes, choose a target or reference, then review before applying. Music and pencil audio are unchanged.'**
  String
  get selectNarrationAcrossScenesChooseTargetReferenceThenReviewBeforeApplyingMusic;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Loudness reference'**
  String get loudnessReference;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Custom target'**
  String get customTarget;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Target loudness (LUFS)'**
  String get targetLoudnessLufs;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose a target between -30 and -10 LUFS.'**
  String get chooseTargetBetween3010Lufs;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select all narration clips'**
  String get selectAllNarrationClips;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This project has no narration clips.'**
  String get projectHasNoNarrationClips;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Silent or muted recording retained.'**
  String get silentMutedRecordingRetained;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Target not reached safely.'**
  String get targetNotReachedSafely;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Leveled audio prepared.'**
  String get leveledAudioPrepared;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Already at target; unchanged.'**
  String get alreadyAtTargetUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Listen before'**
  String get listenBefore;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Listen after'**
  String get listenAfter;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Measure and prepare loudness'**
  String get measurePrepareLoudness;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Original recordings are preserved. Lossless prepared audio increases project size. Clips within 0.5 LU of the target remain unchanged when their peaks are safe.'**
  String
  get originalRecordingsPreservedLosslessPreparedAudioIncreasesProjectSizeClipsWithin0;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'I reviewed the selected audio levels.'**
  String get iReviewedSelectedAudioLevels;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The project changed. Reopen loudness leveling.'**
  String get projectChangedReopenLoudnessLeveling;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid loudness draft.'**
  String get invalidLoudnessDraft;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to process recording.'**
  String get unableProcessRecording;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to measure recording loudness.'**
  String get unableMeasureRecordingLoudness;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose an audible reference between -30 and -10 LUFS.'**
  String get chooseAudibleReferenceBetween3010Lufs;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Selected audio exceeds the lossless leveling limit.'**
  String get selectedAudioExceedsLosslessLevelingLimit;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Recording is too large for lossless leveling.'**
  String get recordingTooLargeLosslessLeveling;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Some recordings could not reach the target safely. Review or deselect them.'**
  String get someRecordingsCouldNotReachTargetSafelyReviewDeselectThem;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Loudness processing is unavailable on this platform.'**
  String get loudnessProcessingUnavailableOnPlatform;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pen refinement was unavailable; review the proposed accents.'**
  String get penRefinementUnavailableReviewProposedAccents;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Short pointer'**
  String get shortPointer;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'A safer pen shape was chosen to avoid nearby artwork.'**
  String get saferPenShapeChosenAvoidNearbyArtwork;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'New pen accents: {count}. Existing marks are retained. The hand appears during drawing, using Project Settings.'**
  String newPenAccentsExistingMarksRetainedHandAppearsDuringDrawingUsingProject(
    Object count,
  );

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'A locked element must keep its timing and appearance.'**
  String get lockedElementMustKeepTimingAppearance;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Local speech analysis requires a Mac with Apple Silicon.'**
  String get localSpeechAnalysisRequiresMacAppleSilicon;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid synchronization input.'**
  String get invalidSynchronizationInput;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid speech engine.'**
  String get invalidSpeechEngine;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Optional emphasis omitted because it overlaps artwork.'**
  String get optionalEmphasisOmittedBecauseItOverlapsArtwork;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Synchronize scene with narration'**
  String get synchronizeSceneNarration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Analyze narration to prepare an editable preview.'**
  String get analyzeNarrationPrepareEditablePreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Narration is analyzed locally. Scene artwork and text are sent to the existing Script Studio connection for semantic linking.'**
  String
  get narrationAnalyzedLocallySceneArtworkTextSentExistingScriptStudioConnectionSemantic;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add narration'**
  String get addNarration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Import script'**
  String get importScript;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Narration script (optional)'**
  String get narrationScriptOptional;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The recording is the timing authority.'**
  String get recordingTimingAuthority;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Speech language'**
  String get speechLanguage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Detect automatically'**
  String get detectAutomatically;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Allow reviewed semantic drawing order'**
  String get allowReviewedSemanticDrawingOrder;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing order also changes layer compositing. Review overlapping artwork.'**
  String get drawingOrderAlsoChangesLayerCompositingReviewOverlappingArtwork;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pin all existing element timings'**
  String get pinAllExistingElementTimings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Download local speech model (547 MB)'**
  String get downloadLocalSpeechModel547Mb;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Analyze and synchronize'**
  String get analyzeSynchronize;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Cancel analysis'**
  String get cancelAnalysis;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Recognized speech and timing'**
  String get recognizedSpeechTiming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select elements to resynchronize only that part. Edited values are pinned automatically.'**
  String get selectElementsResynchronizeOnlyPartEditedValuesPinnedAutomatically;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Resynchronize scene'**
  String get resynchronizeScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Resynchronize selection'**
  String get resynchronizeSelection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'I reviewed the narration, timing and emphasis preview.'**
  String get iReviewedNarrationTimingEmphasisPreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pen emphasis'**
  String get penEmphasis;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pin start'**
  String get pinStart;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pin duration'**
  String get pinDuration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pin emphasis'**
  String get pinEmphasis;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Emphasis'**
  String get emphasis;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Card corners'**
  String get cardCorners;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'First spoken word'**
  String get firstSpokenWord;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Last spoken word'**
  String get lastSpokenWord;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Start (s)'**
  String get startS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid speech timing.'**
  String get invalidSpeechTiming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid scene synchronization plan.'**
  String get invalidSceneSynchronizationPlan;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Link this element to a spoken phrase.'**
  String get linkElementSpokenPhrase;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Connector dependencies cannot be scheduled.'**
  String get connectorDependenciesCannotScheduled;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw the connector after both connected elements.'**
  String get drawConnectorAfterBothConnectedElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'A pinned time conflicts with its connected elements.'**
  String get pinnedTimeConflictsConnectedElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'A pinned time overlaps another pen movement.'**
  String get pinnedTimeOverlapsAnotherPenMovement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Direct appearance proposed because drawing time is limited.'**
  String get directAppearanceProposedBecauseDrawingTimeLimited;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This element starts too late for its spoken phrase.'**
  String get elementStartsTooLateSpokenPhrase;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing extends beyond its spoken phrase.'**
  String get drawingExtendsBeyondSpokenPhrase;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Review the speech-to-element link.'**
  String get reviewSpeechElementLink;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'A pinned emphasis conflicts with the available time.'**
  String get pinnedEmphasisConflictsAvailableTime;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Optional emphasis omitted to preserve speech synchronization.'**
  String get optionalEmphasisOmittedPreserveSpeechSynchronization;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The pen movements exceed the narration.'**
  String get penMovementsExceedNarration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Resolve synchronization conflicts before applying.'**
  String get resolveSynchronizationConflictsBeforeApplying;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'An emphasis overlaps nearby artwork.'**
  String get emphasisOverlapsNearbyArtwork;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Local speech analysis requires macOS.'**
  String get localSpeechAnalysisRequiresMacOs;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Speech analysis is busy.'**
  String get speechAnalysisBusy;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not download the speech model.'**
  String get couldNotDownloadSpeechModel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Speech analysis cancelled.'**
  String get speechAnalysisCancelled;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid speech model.'**
  String get invalidSpeechModel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid speech language.'**
  String get invalidSpeechLanguage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Download the local speech model first.'**
  String get downloadLocalSpeechModelFirst;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not analyze the recording.'**
  String get couldNotAnalyzeRecording;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Script Studio before synchronizing.'**
  String get signScriptStudioBeforeSynchronizing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scene synchronization requires visual analysis.'**
  String get sceneSynchronizationRequiresVisualAnalysis;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The scene changed. Reopen synchronization to review the current scene.'**
  String get sceneChangedReopenSynchronizationReviewCurrentScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Downloading the local speech model'**
  String get downloadingLocalSpeechModel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preparing narration'**
  String get preparingNarration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Analyzing narration'**
  String get analyzingNarration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Understanding the scene'**
  String get understandingScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preparing synchronization'**
  String get preparingSynchronization;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose a narration recording.'**
  String get chooseNarrationRecording;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not synchronize the scene.'**
  String get couldNotSynchronizeScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Only one emphasis is allowed for this point.'**
  String get onlyOneEmphasisAllowedPoint;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Emphasis must follow the completed target.'**
  String get emphasisMustFollowCompletedTarget;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Script is too large.'**
  String get scriptTooLarge;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not read the script.'**
  String get couldNotReadScript;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio is too large.'**
  String get audioTooLarge;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose one or more destinations.'**
  String get chooseOneMoreDestinations;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Export your project'**
  String get exportProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unavailable on this platform.'**
  String get unavailableOnPlatform;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'{rate} fps'**
  String fps(Object rate);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Platforms'**
  String get platforms;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Editing and files'**
  String get editingFiles;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Where will you publish?'**
  String get whereWillYouPublish;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'YouTube video'**
  String get youTubeVideo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'YouTube Shorts'**
  String get youTubeShorts;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Instagram Reels'**
  String get instagramReels;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Facebook Reels'**
  String get facebookReels;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'TikTok video'**
  String get tikTokVideo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Recommended delivery settings. Your original project stays unchanged.'**
  String get recommendedDeliverySettingsOriginalProjectStaysUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Publishing limits depend on the account and upload method.'**
  String get publishingLimitsDependOnAccountUploadMethod;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Delivery details'**
  String get deliveryDetails;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Guidelines'**
  String get guidelines;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Matching compositions are prepared once. Identical delivery settings share one file.'**
  String
  get matchingCompositionsPreparedOnceIdenticalDeliverySettingsShareOneFile;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Files are saved locally. Nothing is uploaded to a platform.'**
  String get filesSavedLocallyNothingUploadedPlatform;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Prepare required compositions'**
  String get prepareRequiredCompositions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Prepare and approve composition'**
  String get prepareApproveComposition;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Export files ({count})'**
  String exportFiles(Object count);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Platform MP4 cannot preserve transparency. Use editing files.'**
  String get platformMp4CannotPreserveTransparencyUseEditingFiles;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'YouTube Shorts must be at most three minutes. Choose YouTube video or shorten a copy of the project.'**
  String get youTubeShortsMustAtMostThreeMinutesChooseYouTubeVideo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Prepare and approve the required compositions first.'**
  String get prepareApproveRequiredCompositionsFirst;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one destination.'**
  String get chooseAtLeastOneDestination;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Up to {minutes} minutes'**
  String upMinutes(Object minutes);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Output name'**
  String get outputName;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid output name.'**
  String get enterValidOutputName;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Camera movements must connect smoothly.'**
  String get cameraMovementsMustConnectSmoothly;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Open larger preview'**
  String get openLargerPreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Composition guidance (optional)'**
  String get compositionGuidanceOptional;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'For example: keep the title together and center the diagram.'**
  String get exampleKeepTitleTogetherCenterDiagram;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Export multiple versions'**
  String get exportMultipleVersions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get original;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'A camera move focuses on artwork before it appears.'**
  String get cameraMoveFocusesOnArtworkBeforeItAppears;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Output version'**
  String get outputVersion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Original composition ✓'**
  String get originalComposition;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get ready;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Needs updating'**
  String get needsUpdating;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Prepare another size'**
  String get prepareAnotherSize;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Review or update output'**
  String get reviewUpdateOutput;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Remove output version'**
  String get removeOutputVersion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Prepare output version'**
  String get prepareOutputVersion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Smart preparation'**
  String get smartPreparation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Fit intact artwork'**
  String get fitIntactArtwork;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preparing scene {count}'**
  String preparingScene(Object count);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approve output version'**
  String get approveOutputVersion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Artwork and audio are shared. This version only changes the composition. Review every scene before approval.'**
  String
  get artworkAudioSharedVersionOnlyChangesCompositionReviewEverySceneBeforeApproval;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'I reviewed the composition, lettering and relationships in every scene.'**
  String get iReviewedCompositionLetteringRelationshipsEveryScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This output needs updating. The source project changed.'**
  String get outputNeedsUpdatingSourceProjectChanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid output dimensions.'**
  String get invalidOutputDimensions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The output must retain every scene exactly once.'**
  String get outputMustRetainEverySceneExactlyOnce;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The output must retain every element exactly once.'**
  String get outputMustRetainEveryElementExactlyOnce;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid element placement.'**
  String get invalidElementPlacement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Some artwork lies outside the output frame.'**
  String get someArtworkLiesOutsideOutputFrame;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Keep grouped artwork together.'**
  String get keepGroupedArtworkTogether;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This scene has manual camera movement. Keep its layout together or review its camera first.'**
  String get sceneHasManualCameraMovementKeepLayoutTogetherReviewCameraFirst;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Manual camera movement must be preserved.'**
  String get manualCameraMovementMustPreserved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Camera timing must stay inside the original scene.'**
  String get cameraTimingMustStayInsideOriginalScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Camera framing must stay inside the output.'**
  String get cameraFramingMustStayInsideOutput;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Visual planning is unavailable.'**
  String get visualPlanningUnavailable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare this output.'**
  String get couldNotPrepareOutput;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Smart preparation failed. Your saved versions are unchanged. Retry or fit intact artwork.'**
  String get smartPreparationFailedSavedVersionsUnchangedRetryFitIntactArtwork;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Up to {count} clips and {size} MB per scene.'**
  String upClipsMbPerScene(Object count, Object size);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'{time} seconds'**
  String seconds(Object time);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Edit audio'**
  String get editAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save trim'**
  String get saveTrim;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reset trim'**
  String get resetTrim;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview original audio'**
  String get previewOriginalAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio playhead'**
  String get audioPlayhead;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Playhead: {time}s'**
  String playheadS(Object time);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Kept duration: {duration}s'**
  String keptDurationS(Object duration);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drag the trim handles to keep a range. Move the playhead to audition any point.'**
  String get dragTrimHandlesKeepRangeMovePlayheadAuditionAnyPoint;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Replace audio'**
  String get replaceAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reorder audio clips'**
  String get reorderAudioClips;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose one or more recordings to add to this scene.'**
  String get chooseOneMoreRecordingsAddScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scene audio clips'**
  String get sceneAudioClips;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Manage scene audio clips'**
  String get manageSceneAudioClips;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add audio clips'**
  String get addAudioClips;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add recordings, review their order, then apply once. Changes remain a draft until applied.'**
  String get addRecordingsReviewTheirOrderThenApplyOnceChangesRemainDraftUntil;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Arrange clips consecutively'**
  String get arrangeClipsConsecutively;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Starts at {start}s · duration {duration}s'**
  String startsAtSDurationS(Object start, Object duration);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Start in scene (seconds)'**
  String get startSceneSeconds;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Extend the scene hold to fit audio'**
  String get extendSceneHoldFitAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio import failed: {files}'**
  String audioImportFailed(Object files);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to import audio.'**
  String get unableImportAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Too many audio clips.'**
  String get tooManyAudioClips;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid audio timing.'**
  String get invalidAudioTiming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Voiceover clips cannot overlap.'**
  String get voiceoverClipsCannotOverlap;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio is still loading.'**
  String get audioStillLoading;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The scene changed. Reopen audio editing.'**
  String get sceneChangedReopenAudioEditing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio exceeds the scene. Extend the scene hold or adjust timing.'**
  String get audioExceedsSceneExtendSceneHoldAdjustTiming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String secondsAbbreviationValue(Object seconds);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Review repaired scene'**
  String get reviewRepairedScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Mark entire element'**
  String get markEntireElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Describe each marked element before batch generation.'**
  String get describeEachMarkedElementBeforeBatchGeneration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Allow replacing existing pixels inside this area'**
  String get allowReplacingExistingPixelsInsideArea;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use for damaged cut edges. Pixels outside the marked area remain protected. Review again after changing this option.'**
  String
  get useDamagedCutEdgesPixelsOutsideMarkedAreaRemainProtectedReviewAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generate all marked proposals'**
  String get generateAllMarkedProposals;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not open artwork completion. Try again.'**
  String get couldNotOpenArtworkCompletionTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Complete selected artwork with AI'**
  String get completeSelectedArtworkAi;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Mark transparent missing areas and describe the missing part. Existing pixels are protected by default. Hidden details are inferred; review each proposal before applying.'**
  String
  get markTransparentMissingAreasDescribeMissingPartExistingPixelsProtectedByDefault;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Original · drag to mark the repair area'**
  String get originalDragMarkRepairArea;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Proposed drawing · inspect before approval'**
  String get proposedDrawingInspectBeforeApproval;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Describe the missing part'**
  String get describeMissingPart;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'I reviewed and approve this element'**
  String get iReviewedApproveElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generate repair proposal'**
  String get generateRepairProposal;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Apply approved repairs'**
  String get applyApprovedRepairs;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The project changed. Reopen artwork completion.'**
  String get projectChangedReopenArtworkCompletion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select visible, unlocked reference images only.'**
  String get selectVisibleUnlockedReferenceImagesOnly;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to prepare a safe repair. Original artwork is unchanged.'**
  String get unablePrepareSafeRepairOriginalArtworkUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Your ideas start with a line'**
  String get ideasStartLine;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Your ideas {highlight}'**
  String ideas(Object highlight);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'start with a line'**
  String get startLine;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Turn your ideas into a drawn video'**
  String get turnIdeasIntoDrawnVideo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Continue where you left off'**
  String get continueWhereYouLeftOff;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Search projects'**
  String get searchProjects;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'No matching projects'**
  String get noMatchingProjects;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Startup sound'**
  String get startupSound;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preparing drawing space…'**
  String get preparingDrawingSpace;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to prepare drawing space'**
  String get unablePrepareDrawingSpace;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing order contains duplicate elements.'**
  String get drawingOrderContainsDuplicateElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing order'**
  String get drawingOrder;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Order whole scene'**
  String get orderWholeScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Order selection'**
  String get orderSelection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Remaining elements: {count}'**
  String remainingElements(Object count);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Undo last choice'**
  String get undoLastChoice;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Restart order'**
  String get restartOrder;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Selected elements keep their slots; clicks change their order within those slots.'**
  String get selectedElementsKeepTheirSlotsClicksChangeTheirOrderWithinSlots;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Clicked elements draw first; the remaining elements keep their relative order.'**
  String get clickedElementsDrawFirstRemainingElementsKeepTheirRelativeOrder;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Visible group members keep their relative order; hidden elements keep their positions.'**
  String
  get visibleGroupMembersKeepTheirRelativeOrderHiddenElementsKeepTheirPositions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing order {order}: {name}'**
  String drawingOrderDescription(Object order, Object name);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing order changed. Start again.'**
  String get drawingOrderChangedStartAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing order requires unique graphic IDs.'**
  String get drawingOrderRequiresUniqueGraphicIds;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This text changed or was removed. Reopen it to edit the latest version.'**
  String get textChangedRemovedReopenItEditLatestVersion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Display and playback range'**
  String get displayPlaybackRange;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Play project'**
  String get playProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Play scene'**
  String get playScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview selection'**
  String get previewSelection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Camera edit discarded because the project changed.'**
  String get cameraEditDiscardedBecauseProjectChanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enable camera movement'**
  String get enableCameraMovement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Back to library'**
  String get backLibrary;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Focus on elements'**
  String get focusOnElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Free movement'**
  String get freeMovement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advanced;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabled;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Camera times are relative to the current scene.'**
  String get cameraTimesRelativeCurrentScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Framing preview shows completed artwork. Scene playback keeps the drawing timing.'**
  String get framingPreviewShowsCompletedArtworkScenePlaybackKeepsDrawingTiming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Start frame'**
  String get startFrame;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'End frame'**
  String get endFrame;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use current view'**
  String get useCurrentView;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Movement duration (s)'**
  String get movementDurationS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Return to previous view'**
  String get returnPreviousView;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview movement'**
  String get previewMovement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save movement'**
  String get saveMovement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Delete movement'**
  String get deleteMovement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add camera movement'**
  String get addCameraMovement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Show playhead'**
  String get showPlayhead;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Displayed period'**
  String get displayedPeriod;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Loop range'**
  String get loopRange;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Adjust preview range'**
  String get adjustPreviewRange;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get project;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scene'**
  String get scene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Selection'**
  String get selection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Fit project'**
  String get fitProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Fit current scene'**
  String get fitCurrentScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Fit selection'**
  String get fitSelection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Timeline view'**
  String get timelineView;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Visible time'**
  String get visibleTime;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Resize timeline'**
  String get resizeTimeline;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drag to resize · arrow keys when focused'**
  String get dragResizeArrowKeysWhenFocused;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Voiceover'**
  String get voiceover;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scenes'**
  String get scenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing sound'**
  String get drawingSound;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Background music'**
  String get backgroundMusic;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Show in layers'**
  String get showLayers;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Focus on selection'**
  String get focusOnSelection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Space around selection'**
  String get spaceAroundSelection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Update framing from elements'**
  String get updateFramingElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Missing focus targets'**
  String get missingFocusTargets;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Some focus targets are missing. Saved framing is preserved.'**
  String get someFocusTargetsMissingSavedFramingPreserved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Hidden targets are excluded when updating framing.'**
  String get hiddenTargetsExcludedWhenUpdatingFraming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'No visible focus targets remain. Saved motion can still play or be removed.'**
  String get noVisibleFocusTargetsRemainSavedMotionCanStillPlayRemoved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select at least one visible element.'**
  String get selectAtLeastOneVisibleElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This selection has no valid focus bounds.'**
  String get selectionHasNoValidFocusBounds;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Wait for the scene to finish loading.'**
  String get waitSceneFinishLoading;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Selection exceeds the supported camera framing range.'**
  String get selectionExceedsSupportedCameraFramingRange;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Framing is captured when applied. Moving elements, changing timing or ungrouping does not change it. Update framing explicitly to use current elements.'**
  String
  get framingCapturedWhenAppliedMovingElementsChangingTimingUngroupingDoesNotChange;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Focus'**
  String get focus;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scene playback'**
  String get scenePlayback;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project playback'**
  String get projectPlayback;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Adjust timing to see framing'**
  String get adjustTimingSeeFraming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Check highlighted settings.'**
  String get checkHighlightedSettings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Focus disabled'**
  String get focusDisabled;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saved camera effect'**
  String get savedCameraEffect;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Space around element'**
  String get spaceAroundElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Return transition (s)'**
  String get returnTransitionS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Effect ends at'**
  String get effectEndsAt;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enable focus effect'**
  String get enableFocusEffect;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Disable without removing settings'**
  String get disableWithoutRemovingSettings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Remove focus effect'**
  String get removeFocusEffect;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview motion'**
  String get previewMotion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Show framing'**
  String get showFraming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Motion preview · not saved'**
  String get motionPreviewNotSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video framing · editor guide'**
  String get videoFramingEditorGuide;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Temporary playback · with audio'**
  String get temporaryPlaybackAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Range start'**
  String get rangeStart;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Range end'**
  String get rangeEnd;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Fit range'**
  String get fitRange;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Full timeline'**
  String get fullTimeline;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Time around selection'**
  String get timeAroundSelection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Loop on'**
  String get loopOn;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Loop off'**
  String get loopOff;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The camera stays focused until the scene ends. Later camera effects are not allowed.'**
  String get cameraStaysFocusedUntilSceneEndsLaterCameraEffectsNotAllowed;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Focus on element'**
  String get focusOnElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview selected segment'**
  String get previewSelectedSegment;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview range'**
  String get previewRange;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Loop this segment'**
  String get loopSegment;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Focus transition (s)'**
  String get focusTransitionS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Focus hold (s)'**
  String get focusHoldS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Return to starting camera'**
  String get returnStartingCamera;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Frame this element smoothly, then optionally return.'**
  String get frameElementSmoothlyThenOptionallyReturn;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Framing is captured when applied. Moving the element or changing its timing later does not move this effect.'**
  String
  get framingCapturedWhenAppliedMovingElementChangingTimingLaterDoesNotMove;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Temporary playback range. Your project and export stay unchanged.'**
  String get temporaryPlaybackRangeProjectExportStayUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Before selection (s)'**
  String get beforeSelectionS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'After selection (s)'**
  String get afterSelectionS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid time.'**
  String get enterValidTime;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid focus timing.'**
  String get invalidFocusTiming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select one visible element.'**
  String get selectOneVisibleElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This element has no valid focus bounds.'**
  String get elementHasNoValidFocusBounds;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Focus overlaps an existing camera effect. Choose another time.'**
  String get focusOverlapsExistingCameraEffectChooseAnotherTime;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The camera has an invalid start state.'**
  String get cameraHasInvalidStartState;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'No playable segment is available.'**
  String get noPlayableSegmentAvailable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview end must follow its start.'**
  String get previewEndMustFollowStart;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select a visible element to preview.'**
  String get selectVisibleElementPreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid preview margin.'**
  String get invalidPreviewMargin;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Move only'**
  String get moveOnly;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drag selected elements without resizing'**
  String get dragSelectedElementsWithoutResizing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Delete selected elements'**
  String get deleteSelectedElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addFavorites;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFavorites;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Star a shape to find it here.'**
  String get starShapeFindItHere;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Browse shapes'**
  String get browseShapes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not save favorites. Try again.'**
  String get couldNotSaveFavoritesTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Edit shape'**
  String get editShape;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Curvature'**
  String get curvature;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Arrowhead size'**
  String get arrowheadSize;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reverse arrow direction'**
  String get reverseArrowDirection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reset shape'**
  String get resetShape;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drag the handles or use the controls below.'**
  String get dragHandlesUseControlsBelow;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Lock the image in Layers, then use the pen, line or arrow tool above it. Annotations draw in order with their own delay and drawing duration. Select both and Group to move or resize together.'**
  String get lockImageLayersThenUsePenLineArrowToolAboveItAnnotations;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Import PNG / JPEG'**
  String get importPngJpeg;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Image settings'**
  String get imageSettings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Images follow the drawing order and remain visible until the scene ends. Duration controls the entrance.'**
  String
  get imagesFollowDrawingOrderRemainVisibleUntilSceneEndsDurationControlsEntrance;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Instant'**
  String get instant;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Image reveal'**
  String get imageReveal;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Image timing'**
  String get imageTiming;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Image frame and background'**
  String get imageFrameBackground;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Image padding (px)'**
  String get imagePaddingPx;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Corner radius (px)'**
  String get cornerRadiusPx;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Frame width (px)'**
  String get frameWidthPx;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Frame color'**
  String get frameColor;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Image background'**
  String get imageBackground;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drag on the original image to crop. The original is kept.'**
  String get dragOnOriginalImageCropOriginalKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reset crop'**
  String get resetCrop;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Crop left (%)'**
  String get cropLeft;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Crop top (%)'**
  String get cropTop;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Crop width (%)'**
  String get cropWidth;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Crop height (%)'**
  String get cropHeight;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not apply image settings'**
  String get couldNotApplyImageSettings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not load image'**
  String get couldNotLoadImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder scenes'**
  String get dragReorderScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the project action. Please try again.'**
  String get couldNotCompleteProjectActionPleaseTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Repair and update approved artwork'**
  String get repairUpdateApprovedArtwork;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Detailed element analysis timed out. Saved artwork is unchanged. Retry or select animation regions manually.'**
  String
  get detailedElementAnalysisTimedOutSavedArtworkUnchangedRetrySelectAnimationRegions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Analyzing detailed element boundaries. This may take several minutes; you can cancel. Saved artwork is unchanged.'**
  String
  get analyzingDetailedElementBoundariesMayTakeSeveralMinutesYouCanCancelSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Number of scenes'**
  String get numberScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'From the script'**
  String get fromScript;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Between scenes'**
  String get betweenScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project transition'**
  String get projectTransition;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Cut to an empty board'**
  String get cutEmptyBoard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Fade to an empty board'**
  String get fadeEmptyBoard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Wipe to an empty board'**
  String get wipeEmptyBoard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Each scene gets a separate full-resolution image. Generate and approve each scene, then add them in order.'**
  String
  get eachSceneGetsSeparateFullResolutionImageGenerateApproveEachSceneThen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Planning again keeps approved scenes and adds a new plan. Use Add scene to continue the current sequence.'**
  String get planningAgainKeepsApprovedScenesAddsNewPlanUseAddSceneContinue;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Describe the next scene'**
  String get describeNextScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add scene'**
  String get addScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approved scenes'**
  String get approvedScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Only approved scenes are added.'**
  String get onlyApprovedScenesAdded;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The plan did not match the requested scene count. Choose a count and plan again. Saved artwork is unchanged.'**
  String get planDidNotMatchRequestedSceneCountChooseCountPlanAgainSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Sign in to ChatGPT from Script studio, then retry. Saved artwork is unchanged.'**
  String get signChatGptScriptStudioThenRetrySavedArtworkUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The image service rejected authentication after reconnecting. You are not signed out. Try again later. Saved artwork is unchanged.'**
  String
  get imageServiceRejectedAuthenticationAfterReconnectingYouNotSignedOutTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The image generation limit was reached. Wait for it to reset. Saved artwork is unchanged.'**
  String get imageGenerationLimitReachedWaitItResetSavedArtworkUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save board snapshot (PNG, 4K+)'**
  String get saveBoardSnapshotPng4k;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saving snapshot...'**
  String get savingSnapshot;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Snapshot saved'**
  String get snapshotSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select and move'**
  String get selectMove;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Freehand pen'**
  String get freehandPen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw line'**
  String get drawLine;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw arrow'**
  String get drawArrow;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw rectangle'**
  String get drawRectangle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draw ellipse'**
  String get drawEllipse;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Swooping underline'**
  String get swoopingUnderline;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Wavy underline'**
  String get wavyUnderline;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Zigzag underline'**
  String get zigzagUnderline;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Hatching'**
  String get hatching;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Loose oval ring'**
  String get looseOvalRing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Bottom bracket'**
  String get bottomBracket;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Checkmark'**
  String get checkmark;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Cross mark'**
  String get crossMark;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Spiral'**
  String get spiral;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Corner frame'**
  String get cornerFrame;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose a shape, then drag on the canvas'**
  String get chooseShapeThenDragOnCanvas;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Doodle presets'**
  String get doodlePresets;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Doodle library'**
  String get doodleLibrary;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Underlines'**
  String get underlines;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Arrows'**
  String get arrows;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Frames & brackets'**
  String get framesBrackets;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Marks & accents'**
  String get marksAccents;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Shading & texture'**
  String get shadingTexture;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Double underline'**
  String get doubleUnderline;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Looping flourish'**
  String get loopingFlourish;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scribble ground'**
  String get scribbleGround;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Curved arrow'**
  String get curvedArrow;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Emphasis rays'**
  String get emphasisRays;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Underbrace'**
  String get underbrace;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saved palettes'**
  String get savedPalettes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Loading palettes'**
  String get loadingPalettes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not load palettes'**
  String get couldNotLoadPalettes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not save palettes'**
  String get couldNotSavePalettes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save palette'**
  String get savePalette;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Palette name'**
  String get paletteName;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Delete palette'**
  String get deletePalette;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Delete palette?'**
  String get deletePaletteConfirmation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save your current and recent colors as a named palette.'**
  String get saveCurrentRecentColorsAsNamedPalette;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Includes current and recent colors. Saved separately from the drawing.'**
  String get includesCurrentRecentColorsSavedSeparatelyDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Up to 12 palettes. Delete one to save another.'**
  String get up12PalettesDeleteOneSaveAnother;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter a palette name (up to 40 characters)'**
  String get enterPaletteNameUp40Characters;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'A palette with this name already exists'**
  String get paletteNameAlreadyExists;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Recent colors'**
  String get recentColors;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not save recent colors'**
  String get couldNotSaveRecentColors;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Custom color'**
  String get customColor;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get hue;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Color saturation and brightness'**
  String get colorSaturationBrightness;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter six HEX digits'**
  String get enterSixHexDigits;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing color'**
  String get drawingColor;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing thickness'**
  String get drawingThickness;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Finish drawing'**
  String get finishDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Image region: approve SVG conversion for hand drawing.'**
  String get imageRegionApproveSvgConversionHandDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add images and approved SVG — images have no pen paths'**
  String get addImagesApprovedSvgImagesHaveNoPenPaths;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add approved SVG elements to project'**
  String get addApprovedSvgElementsProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Review SVG detail'**
  String get reviewSvgDetail;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Images appear complete unless image animation is enabled in project settings. When regions exist, only those regions are added. Approved SVG regions use the normal vector drawing settings.'**
  String
  get imagesAppearCompleteUnlessImageAnimationEnabledProjectSettingsWhenRegionsExist;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Suggest detailed element regions'**
  String get suggestDetailedElementRegions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Convert regions to detailed SVG locally'**
  String get convertRegionsDetailedSvgLocally;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Review region boundaries before converting. SVG tracing preserves detail approximately; paper backgrounds remain. Approve each vector preview independently.'**
  String
  get reviewRegionBoundariesBeforeConvertingSvgTracingPreservesDetailApproximatelyPaperBackgrounds;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Vector preview — not yet approved'**
  String get vectorPreviewNotYetApproved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approved SVG element'**
  String get approvedSvgElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approve SVG element'**
  String get approveSvgElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Export approved SVG elements'**
  String get exportApprovedSvgElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Animate reference images'**
  String get animateReferenceImages;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Off: show each image immediately. On: use the selected entrance style.'**
  String get offShowEachImageImmediatelyOnUseSelectedEntranceStyle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to open visual reference studio. Your project is unchanged.'**
  String get unableOpenVisualReferenceStudioProjectUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not save the director profile. Your selection and artwork are unchanged.'**
  String get couldNotSaveDirectorProfileSelectionArtworkUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Visual reference studio'**
  String get visualReferenceStudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use your ChatGPT connection. Choose a visual reference once, then review each generated image before approval.'**
  String
  get useChatGptConnectionChooseVisualReferenceOnceThenReviewEachGenerated;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose visual reference'**
  String get chooseVisualReference;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Plan reference scenes'**
  String get planReferenceScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Candidate preview — approved artwork is unchanged'**
  String get candidatePreviewApprovedArtworkUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approve this image'**
  String get approveImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Regions retain original pixels and paper background. They reveal as images, not pen paths. Only selected regions are added when regions exist.'**
  String get regionsRetainOriginalPixelsPaperBackgroundTheyRevealAsImagesNotPen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drag over a region in the image'**
  String get dragOverRegionImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select animation regions'**
  String get selectAnimationRegions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Name this image region'**
  String get nameImageRegion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Describe an image revision'**
  String get describeImageRevision;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Describe a scene revision'**
  String get describeSceneRevision;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generate scene with reference'**
  String get generateSceneReference;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Propose scene revision'**
  String get proposeSceneRevision;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generate image with reference'**
  String get generateImageReference;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Propose image revision'**
  String get proposeImageRevision;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Revise selected element'**
  String get reviseSelectedElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Remove region'**
  String get removeRegion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approve element revision'**
  String get approveElementRevision;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add approved images to project'**
  String get addApprovedImagesProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Stop image generation'**
  String get stopImageGeneration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approved images convert automatically to SVG when added, ready for pen drawing. With regions, each region becomes a separate editable SVG.'**
  String
  get approvedImagesConvertAutomaticallySvgWhenAddedReadyPenDrawingRegionsEach;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Adding converts approved images to SVG locally. New conversions remove near-white exterior backgrounds while preserving enclosed white areas. Review pale edges and shading before use.'**
  String
  get addingConvertsApprovedImagesSvgLocallyNewConversionsRemoveNearWhiteExterior;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Converts automatically to SVG when added.'**
  String get convertsAutomaticallySvgWhenAdded;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Element separation could not finish. Approved images and completed elements are saved. Continue to retry the remaining scenes.'**
  String
  get elementSeparationCouldNotFinishApprovedImagesCompletedElementsSavedContinueRetry;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Clear recent projects'**
  String get clearRecentProjects;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Recent list cleared. Project files are kept.'**
  String get recentListClearedProjectFilesKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Removed from recents. Project file is kept.'**
  String get removedRecentsProjectFileKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not update recent projects. Please try again.'**
  String get couldNotUpdateRecentProjectsPleaseTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not open the project location. The file may have moved or be inaccessible.'**
  String get couldNotOpenProjectLocationFileMayHaveMovedInaccessible;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'No recent projects. Open a project to add it here.'**
  String get noRecentProjectsOpenProjectAddItHere;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Local project snapshot'**
  String get localProjectSnapshot;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder'**
  String get dragReorder;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project actions'**
  String get projectActions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Show in Finder'**
  String get showFinder;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Copy file path'**
  String get copyFilePath;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveDown;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Remove from recents'**
  String get removeRecents;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Prepare and add approved scenes'**
  String get prepareAddApprovedScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Advanced adjustments'**
  String get advancedAdjustments;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Separating elements'**
  String get separatingElements;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Converting elements to SVG'**
  String get convertingElementsSvg;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Stop preparation'**
  String get stopPreparation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatically separate elements and convert them to SVG. Completed work is reused when you continue.'**
  String
  get automaticallySeparateElementsConvertThemSvgCompletedWorkReusedWhenYouContinue;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preparation stopped. Completed elements are saved; continue to finish the remaining scenes.'**
  String
  get preparationStoppedCompletedElementsSavedContinueFinishRemainingScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add as SVG for pen drawing'**
  String get addAsSvgPenDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Processing…'**
  String get processing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'SVG conversion could not finish. Saved images and completed SVG elements are preserved. Retry, or split large images into smaller regions.'**
  String
  get svgConversionCouldNotFinishSavedImagesCompletedSvgElementsPreservedRetry;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'No ChatGPT model is ready. Return to Script studio, refresh the connection and select a model. Saved artwork is unchanged.'**
  String get noChatGptModelReadyReturnScriptStudioRefreshConnectionSelectModel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not complete this step. Saved artwork is unchanged. Check ChatGPT connection and image availability.'**
  String
  get couldNotCompleteStepSavedArtworkUnchangedCheckChatGptConnectionImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Custom layout'**
  String get customLayout;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Central idea and branches'**
  String get centralIdeaBranches;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Sequential steps'**
  String get sequentialSteps;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Two-column comparison'**
  String get twoColumnComparison;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Layout updated locally. Review the preview before approval.'**
  String get layoutUpdatedLocallyReviewPreviewBeforeApproval;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Built-in illustration'**
  String get builtIllustration;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Composition review'**
  String get compositionReview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Check the focal idea, readable captions and meaningful connections before approval.'**
  String get checkFocalIdeaReadableCaptionsMeaningfulConnectionsBeforeApproval;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Improve this composition'**
  String get improveComposition;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Review how the drawings relate; no connections are defined.'**
  String get reviewHowDrawingsRelateNoConnectionsDefined;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The heading may dominate the board.'**
  String get headingMayDominateBoard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Some drawings may be too small to read.'**
  String get someDrawingsMayTooSmallRead;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Some elements overlap. Check that the overlap is intentional.'**
  String get someElementsOverlapCheckOverlapIntentional;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choosing a font here applies it to the whole text.'**
  String get choosingFontHereAppliesItWholeText;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Arabic font'**
  String get arabicFont;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'English font'**
  String get englishFont;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'One font for both languages'**
  String get oneFontBothLanguages;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Separate Arabic and English fonts'**
  String get separateArabicEnglishFonts;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Mixed text uses each language font within the same editable text.'**
  String get mixedTextUsesEachLanguageFontWithinSameEditableText;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic by text language'**
  String get automaticByTextLanguage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Text and drawing style'**
  String get textDrawingStyle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Title font'**
  String get titleFont;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Body font'**
  String get bodyFont;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Classic line art'**
  String get classicLineArt;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Colored sketchnote'**
  String get coloredSketchnote;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Fonts affect editable text only. Drawings keep their own shapes and colors.'**
  String get fontsAffectEditableTextOnlyDrawingsKeepTheirOwnShapesColors;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Clean board, connected visual ideas, dark ink and restrained pastel fills. Review every scene before approval.'**
  String
  get cleanBoardConnectedVisualIdeasDarkInkRestrainedPastelFillsReviewEvery;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The new drawing style applies when you plan again. Existing drawings are kept.'**
  String get newDrawingStyleAppliesWhenYouPlanAgainExistingDrawingsKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Design settings saved. Font changes do not use AI tokens.'**
  String get designSettingsSavedFontChangesDoNotUseAiTokens;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Colored sketchnote · editable text and SVG · colors appear on completion'**
  String get coloredSketchnoteEditableTextSvgColorsAppearOnCompletion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing rejected: invalid SVG path syntax. Saved drawings are unchanged.'**
  String get drawingRejectedInvalidSvgPathSyntaxSavedDrawingsUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing rejected: a path is empty or outside the drawing area. Saved drawings are unchanged.'**
  String get drawingRejectedPathEmptyOutsideDrawingAreaSavedDrawingsUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing rejected: unsupported color. Use #RRGGBB or none. Saved drawings are unchanged.'**
  String get drawingRejectedUnsupportedColorUseRrggbbNoneSavedDrawingsUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing rejected: a path has neither stroke nor fill. Saved drawings are unchanged.'**
  String get drawingRejectedPathHasNeitherStrokeNorFillSavedDrawingsUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing rejected: no drawable strokes. Saved drawings are unchanged.'**
  String get drawingRejectedNoDrawableStrokesSavedDrawingsUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing rejected: too much vector data. Saved drawings are unchanged.'**
  String get drawingRejectedTooMuchVectorDataSavedDrawingsUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing rejected: unsupported SVG features. Saved drawings are unchanged.'**
  String get drawingRejectedUnsupportedSvgFeaturesSavedDrawingsUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {account}'**
  String signedAs(Object account);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Plan: {plan}'**
  String plan(Object plan);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get model;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reasoning effort'**
  String get reasoningEffort;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Signed in successfully.'**
  String get signedSuccessfully;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed. Please try again.'**
  String get signFailedPleaseTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Finish signing in in your browser. This page updates automatically.'**
  String get finishSigningBrowserPageUpdatesAutomatically;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Signed out. Your saved work is still available.'**
  String get signedOutSavedWorkStillAvailable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not save model preferences. Your current selection still works.'**
  String get couldNotSaveModelPreferencesCurrentSelectionStillWorks;

  /// Reasoning effort display value; preserves the existing English fallback while the serialized/model identifier remains unchanged.
  ///
  /// In en, this message translates to:
  /// **'none'**
  String get effortNone;

  /// Reasoning effort display value; preserves the existing English fallback while the serialized/model identifier remains unchanged.
  ///
  /// In en, this message translates to:
  /// **'minimal'**
  String get effortMinimal;

  /// Reasoning effort display value; preserves the existing English fallback while the serialized/model identifier remains unchanged.
  ///
  /// In en, this message translates to:
  /// **'low'**
  String get effortLow;

  /// Reasoning effort display value; preserves the existing English fallback while the serialized/model identifier remains unchanged.
  ///
  /// In en, this message translates to:
  /// **'medium'**
  String get effortMedium;

  /// Reasoning effort display value; preserves the existing English fallback while the serialized/model identifier remains unchanged.
  ///
  /// In en, this message translates to:
  /// **'high'**
  String get effortHigh;

  /// Reasoning effort display value; preserves the existing English fallback while the serialized/model identifier remains unchanged.
  ///
  /// In en, this message translates to:
  /// **'xhigh'**
  String get effortXhigh;

  /// Reasoning effort display value; preserves the existing English fallback while the serialized/model identifier remains unchanged.
  ///
  /// In en, this message translates to:
  /// **'max'**
  String get effortMax;

  /// Reasoning effort display value; preserves the existing English fallback while the serialized/model identifier remains unchanged.
  ///
  /// In en, this message translates to:
  /// **'ultra'**
  String get effortUltra;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Script studio'**
  String get scriptStudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Script'**
  String get script;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scenes and preview'**
  String get scenesPreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approved library'**
  String get approvedLibrary;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Connect Codex'**
  String get connectCodex;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Refresh connection'**
  String get refreshConnection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Sign in with ChatGPT'**
  String get signChatGpt;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Tokens this session: {input} in / {output} out'**
  String tokensSessionOut(Object input, Object output);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Retry loading drafts'**
  String get retryLoadingDrafts;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Plan first, reuse approved drawings, then generate only what is missing.'**
  String get planFirstReuseApprovedDrawingsThenGenerateOnlyWhatMissing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Codex receives your script, brief and matching library descriptions when you generate. Uses your ChatGPT account limits; no API key is used.'**
  String
  get codexReceivesScriptBriefMatchingLibraryDescriptionsWhenYouGenerateUsesChat;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video script'**
  String get videoScript;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audience, style and recurring characters'**
  String get audienceStyleRecurringCharacters;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Whiteboard Classic · editable SVG drawings · original colors appear on completion'**
  String
  get whiteboardClassicEditableSvgDrawingsOriginalColorsAppearOnCompletion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Plan scenes'**
  String get planScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Start with your script to plan scenes.'**
  String get startScriptPlanScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This scene has missing drawings. Generate them or choose approved library assets.'**
  String get sceneHasMissingDrawingsGenerateThemChooseApprovedLibraryAssets;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generate missing drawings'**
  String get generateMissingDrawings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approve scene and save drawings'**
  String get approveSceneSaveDrawings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get approved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Editable text'**
  String get editableText;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reused from library'**
  String get reusedLibrary;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Draft drawing'**
  String get draftDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'New drawing needed'**
  String get newDrawingNeeded;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Describe a change to this scene'**
  String get describeChangeScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Revise this scene only'**
  String get reviseSceneOnly;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Search names, categories and tags'**
  String get searchNamesCategoriesTags;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Open library folder'**
  String get openLibraryFolder;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'No approved drawings yet.'**
  String get noApprovedDrawingsYet;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Approved scenes: {count}'**
  String approvedSceneCount(Object count);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add approved scenes to project'**
  String get addApprovedScenesProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose an approved drawing'**
  String get chooseApprovedDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Replace this draft plan?'**
  String get replaceDraftPlan;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'A new plan replaces these draft scenes after successful generation. Approved library drawings and your project stay available.'**
  String
  get newPlanReplacesDraftScenesAfterSuccessfulGenerationApprovedLibraryDrawingsProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Create new plan'**
  String get createNewPlan;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatic attention review is complete. Send a specific follow-up to reconsider camera motion.'**
  String
  get automaticAttentionReviewCompleteSendSpecificFollowUpReconsiderCameraMotion;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Kept the existing semantic reveal and emphasis; no additional camera movement was needed.'**
  String get keptExistingSemanticRevealEmphasisNoAdditionalCameraMovementNeeded;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Visual attention review was unavailable; the complete board was kept.'**
  String get visualAttentionReviewUnavailableCompleteBoardKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Independent context boundaries were not verified; the complete board was kept instead of accepting a crop.'**
  String
  get independentContextBoundariesWereNotVerifiedCompleteBoardKeptInsteadAcceptingCrop;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The optional attention review did not approve a safe camera change; the complete board was kept.'**
  String
  get optionalAttentionReviewDidNotApproveSafeCameraChangeCompleteBoardKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reviewing attention without unnecessary camera movement…'**
  String get reviewingAttentionWithoutUnnecessaryCameraMovement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reading current scene speech…'**
  String get readingCurrentSceneSpeech;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Camera focus cannot replace manual camera moves.'**
  String get cameraFocusCannotReplaceManualCameraMoves;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid camera focus request.'**
  String get invalidCameraFocusRequest;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Read current scene speech before focusing the camera.'**
  String get readCurrentSceneSpeechBeforeFocusingCamera;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Invalid camera focus target.'**
  String get invalidCameraFocusTarget;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The focus target already fills the view.'**
  String get focusTargetAlreadyFillsView;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This phrase has no quiet camera window after the target appears.'**
  String get phraseHasNoQuietCameraWindowAfterTargetAppears;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not preview this scene. Try revising its drawings.'**
  String get couldNotPreviewSceneTryRevisingDrawings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pause preview'**
  String get pausePreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview drawing'**
  String get previewDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Install Codex on this device, then reconnect.'**
  String get installCodexOnDeviceThenReconnect;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Sign in to ChatGPT, then refresh the connection.'**
  String get signChatGptThenRefreshConnection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not verify account limits. Try reconnecting.'**
  String get couldNotVerifyAccountLimitsTryReconnecting;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Your Codex limit is reached. Saved work is still available.'**
  String get codexLimitReachedSavedWorkStillAvailable;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not open sign-in. Try again.'**
  String get couldNotOpenSignTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Connection lost. Saved drafts are available; reconnect to continue.'**
  String get connectionLostSavedDraftsAvailableReconnectContinue;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Stopped. Completed drafts are saved.'**
  String get stoppedCompletedDraftsSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The generated result was invalid. Your previous draft is unchanged.'**
  String get generatedResultInvalidPreviousDraftUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not complete this step. Your saved work is unchanged. Try again.'**
  String get couldNotCompleteStepSavedWorkUnchangedTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Connected to Codex.'**
  String get connectedCodex;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Finish signing in in your browser, then refresh the connection.'**
  String get finishSigningBrowserThenRefreshConnection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Using your saved plan. No AI request needed.'**
  String get usingSavedPlanNoAiRequestNeeded;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Plan saved. Review scenes, then generate missing drawings.'**
  String get planSavedReviewScenesThenGenerateMissingDrawings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generating missing drawings…'**
  String get generatingMissingDrawings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview ready. Check the drawing animation before approval.'**
  String get previewReadyCheckDrawingAnimationBeforeApproval;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scene approved. Its drawings are saved for reuse.'**
  String get sceneApprovedDrawingsSavedReuse;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'people'**
  String get people;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'technology'**
  String get technology;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'education'**
  String get education;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'business'**
  String get business;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'objects'**
  String get objects;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'symbols'**
  String get symbols;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'nature'**
  String get nature;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'health'**
  String get health;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Redraw this element'**
  String get redrawElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Describe the drawing change'**
  String get describeDrawingChange;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Generate revised drawing'**
  String get generateRevisedDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'SVG drawing guide'**
  String get svgDrawingGuide;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Clean paths make better pen animation.'**
  String get cleanPathsMakeBetterPenAnimation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'How colors appear'**
  String get howColorsAppear;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'During drawing, MBSketch follows paths using the pen color and width in project settings. Original SVG colors appear when the element is complete. The SVG alone does not enable gradual hand coloring.'**
  String
  get duringDrawingMbsketchFollowsPathsUsingPenColorWidthProjectSettingsOriginal;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'True vector artwork'**
  String get trueVectorArtwork;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use paths and vector shapes, not embedded PNG or JPG images. Renaming an image to SVG does not create drawable paths.'**
  String get usePathsVectorShapesNotEmbeddedPngJpgImagesRenamingImageSvg;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'One path per pen stroke'**
  String get onePathPerPenStroke;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Keep line art as centerline paths with stroke and fill=\"none\" where no fill is needed. Do not expand pen strokes into filled outlines: the pen may trace both edges instead of drawing one stroke. Check auto-traced images for this problem.'**
  String get keepLineArtAsCenterlinePathsStrokeFillNoneWhereNoFill;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Order and direction'**
  String get orderDirection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Arrange SVG elements in the intended drawing order while preserving visual stacking. Choose each path start and direction deliberately; separate strokes that need a pen lift. Layer names alone do not control animation.'**
  String
  get arrangeSvgElementsIntendedDrawingOrderWhilePreservingVisualStackingChooseEach;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Smooth, efficient curves'**
  String get smoothEfficientCurves;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use smooth curves with only enough points to preserve the shape. Remove duplicate paths, stray points and accidental tiny segments. No single point count or file size guarantees quality.'**
  String
  get useSmoothCurvesOnlyEnoughPointsPreserveShapeRemoveDuplicatePathsStray;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Clean color regions'**
  String get cleanColorRegions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Close intended color regions and set fill and fill-rule to preserve holes. Prefer flat colors for predictable results. Avoid duplicating shared boundaries, which can make the pen trace them again.'**
  String get closeIntendedColorRegionsSetFillFillRulePreserveHolesPreferFlat;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Canvas and margins'**
  String get canvasMargins;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Provide a valid viewBox and positive, proportional dimensions. Leave room for stroke edges without excessive empty margins. Prefer numeric coordinates. A 1000 × 1000 viewBox defines coordinates, not image resolution.'**
  String
  get provideValidViewBoxPositiveProportionalDimensionsLeaveRoomStrokeEdgesWithout;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Simple, self-contained SVG'**
  String get simpleSelfContainedSvg;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Keep styles inside the file; prefer explicit fill, stroke and stroke-width. Avoid external resources, blur, shadows, masks and complex clipping for the most predictable drawing. Effects can look different during animation and on completion.'**
  String
  get keepStylesInsideFilePreferExplicitFillStrokeStrokeWidthAvoidExternal;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Text and handwriting'**
  String get textHandwriting;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Convert text to paths to preserve its appearance without installed fonts, retaining Arabic shaping and joined letters. Font outlines are not handwriting: natural writing requires the actual letter strokes in writing order.'**
  String
  get convertTextPathsPreserveAppearanceWithoutInstalledFontsRetainingArabicShapingJoined;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview at the final size'**
  String get previewAtFinalSize;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Check both animation and finished artwork at the intended size and zoom. Adjust the pen width in the app. SVG paths do not need a 300 DPI setting; video sharpness also depends on export resolution and compression.'**
  String get checkBothAnimationFinishedArtworkAtIntendedSizeZoomAdjustPenWidth;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Copy guide'**
  String get copyGuide;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Copy AI prompt'**
  String get copyAiPrompt;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get copiedClipboard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not copy. Select the text and copy it manually.'**
  String get couldNotCopySelectTextCopyItManually;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Create a complete, valid SVG for: [describe your drawing]. Prepare it for sequential pen drawing in MBSketch using the requirements below. Do not add hidden or duplicate guide paths. Deliver the SVG file.'**
  String
  get createCompleteValidSvgDescribeDrawingPrepareItSequentialPenDrawingMbsketch;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Hold after drawing (s)'**
  String get holdAfterDrawingS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Keep the completed scene visible while narration continues. 0 adds no extra time.'**
  String get keepCompletedSceneVisibleWhileNarrationContinues0AddsNoExtraTime;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Graphite pencil'**
  String get graphitePencil;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Disable Snapping'**
  String get disableSnapping;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enable Snapping'**
  String get enableSnapping;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Rotation (°)'**
  String get rotation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview a sound, then select it.'**
  String get previewSoundThenSelectIt;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'12 seconds · Writing sound'**
  String get value12SecondsWritingSound;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Stop preview'**
  String get stopPreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview sound'**
  String get previewSound;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to preview audio.'**
  String get unablePreviewAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pencil on paper'**
  String get pencilOnPaper;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Soft writing'**
  String get softWriting;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose audio file'**
  String get chooseAudioFile;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Only while drawing'**
  String get onlyWhileDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Fine pen'**
  String get finePen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Front marker'**
  String get frontMarker;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Writing marker'**
  String get writingMarker;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Blue marker'**
  String get blueMarker;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Dark skin marker'**
  String get darkSkinMarker;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Technical pen'**
  String get technicalPen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Wheat skin black pencil'**
  String get wheatSkinBlackPencil;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Wheat skin black fineliner'**
  String get wheatSkinBlackFineliner;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Wheat skin ink pen'**
  String get wheatSkinInkPen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Load more graphics'**
  String get loadMoreGraphics;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Library cleanup'**
  String get libraryCleanup;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scan and clean'**
  String get scanClean;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'No invalid graphics found.'**
  String get noInvalidGraphicsFound;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Removed {count} invalid graphics.'**
  String removedInvalidGraphics(Object count);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'SVG import results'**
  String get svgImportResults;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} graphics.'**
  String importedGraphics(Object count);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not import these files:'**
  String get couldNotImportFiles;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview these graphics before exporting:'**
  String get previewGraphicsBeforeExporting;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Manage library'**
  String get manageLibrary;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Library changes do not remove graphics already placed in scenes.'**
  String get libraryChangesDoNotRemoveGraphicsAlreadyPlacedScenes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'No saved graphics found.'**
  String get noSavedGraphicsFound;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to update the library. Please try again.'**
  String get unableUpdateLibraryPleaseTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'SVG imported with its original margins to protect stroke edges.'**
  String get svgImportedOriginalMarginsProtectStrokeEdges;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'SVG imported. Some effects may look different during drawing. Preview the animation before exporting.'**
  String
  get svgImportedSomeEffectsMayLookDifferentDuringDrawingPreviewAnimationBefore;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview hands'**
  String get previewHands;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose a drawing hand'**
  String get chooseDrawingHand;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Import a PNG in project settings'**
  String get importPngProjectSettings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unlock layer'**
  String get unlockLayer;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Lock layer'**
  String get lockLayer;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Hide layer'**
  String get hideLayer;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Show layer'**
  String get showLayer;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder layers'**
  String get dragReorderLayers;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Top layers draw last. Drag the handle to reorder.'**
  String get topLayersDrawLastDragHandleReorder;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Bundled Arabic font'**
  String get bundledArabicFont;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Arabic text uses the bundled Noto Sans Arabic font.'**
  String get arabicTextUsesBundledNotoSansArabicFont;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The selected font is missing characters. Choose an Arabic font.'**
  String get selectedFontMissingCharactersChooseArabicFont;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Font family'**
  String get fontFamily;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Font style'**
  String get fontStyle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Regular'**
  String get regular;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get bold;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get italic;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Bold Italic'**
  String get boldItalic;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Underline'**
  String get underline;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Strikethrough'**
  String get strikethrough;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Text color'**
  String get textColor;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Write your text'**
  String get writeText;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Live preview'**
  String get livePreview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Write text to preview it'**
  String get writeTextPreviewIt;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'The same outlines used on the canvas and in export.'**
  String get sameOutlinesUsedOnCanvasExport;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Search fonts'**
  String get searchFonts;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Bundled font'**
  String get bundledFont;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Matching styles from this family are selected automatically. If a style is missing, add its file to the font library.'**
  String get importedFileSuppliesOwnFontFaceChooseBoldItalicFileAnotherStyle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to open this font file.'**
  String get unableOpenFontFile;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to save this font file.'**
  String get unableSaveFontFile;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Import and save font (TTF / OTF)'**
  String get importSaveFontTtfOtf;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Import and save font'**
  String get importSaveFont;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saved fonts stay available in MBSketch if the original file is removed.'**
  String get savedFontsStayAvailableMbsketchIfOriginalFileRemoved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saved in MBSketch'**
  String get savedMbsketch;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Included with MBSketch'**
  String get includedMbsketch;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Device fonts'**
  String get deviceFonts;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Available offline'**
  String get availableOffline;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save when selected'**
  String get saveWhenSelected;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Remove saved font'**
  String get removeSavedFont;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Remove saved font?'**
  String get removeSavedFontConfirmation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Text already using this font keeps its embedded copy.'**
  String get textAlreadyUsingFontKeepsEmbeddedCopy;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to render this font. Choose another font file.'**
  String get unableRenderFontChooseAnotherFontFile;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose a font, adjust its style and preview the actual drawing before adding it.'**
  String get chooseFontAdjustStylePreviewActualDrawingBeforeAddingIt;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'B'**
  String get b;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'I'**
  String get i;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'U'**
  String get u;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get secondsUnitUppercase;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Character'**
  String get character;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Rectangle'**
  String get rectangle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Rectangle-rounded'**
  String get rectangleRounded;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Square'**
  String get square;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Square-rounded'**
  String get squareRounded;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Circle'**
  String get circle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Ellipse-Vertical'**
  String get ellipseVertical;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Line-Horizontal'**
  String get lineHorizontal;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Triangle'**
  String get triangle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Speech-Bubble'**
  String get speechBubble;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Thought-Bubble'**
  String get thoughtBubble;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'crossfade'**
  String get crossfadeValueLabel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'wipe'**
  String get wipeValueLabel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'none'**
  String get noneValueLabel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'s'**
  String get secondsUnit;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Complex-script shaping is not yet equivalent to WPF. Import outlined SVG for reference geometry.'**
  String
  get complexScriptShapingNotYetEquivalentWpfImportOutlinedSvgReferenceGeometry;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Relative or implicit nested SVG viewport dimensions are not yet supported during stroke drawing.'**
  String
  get relativeImplicitNestedSvgViewportDimensionsNotYetSupportedDuringStrokeDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Nested SVG viewport clipping requires reference validation; viewport bounds retained.'**
  String
  get nestedSvgViewportClippingRequiresReferenceValidationViewportBoundsRetained;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'This SVG clip path is not yet supported during stroke drawing.'**
  String get svgClipPathNotYetSupportedDuringStrokeDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'SVG clip/mask/filter requires reference validation during stroke drawing; viewport bounds retained.'**
  String
  get svgClipMaskFilterRequiresReferenceValidationDuringStrokeDrawingViewportBounds;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Percentage SVG geometry requires reference validation; viewport bounds retained.'**
  String
  get percentageSvgGeometryRequiresReferenceValidationViewportBoundsRetained;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get tools;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Header actions'**
  String get headerActions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Download Arabic fonts'**
  String get downloadArabicFonts;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'These fonts support Arabic and English. Download once, then use offline. The selected font is embedded when you save the project.'**
  String
  get fontsSupportArabicEnglishDownloadOnceThenUseOfflineSelectedFontEmbedded;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Downloaded • Arabic and English'**
  String get downloadedArabicEnglish;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Arabic and English • Google Fonts'**
  String get arabicEnglishGoogleFonts;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Device fonts are already installed, but may not contain Arabic letters.'**
  String get deviceFontsAlreadyInstalledButMayNotContainArabicLetters;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unable to load fonts. Try again.'**
  String get unableLoadFontsTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not download the font. Check your connection and try again.'**
  String get couldNotDownloadFontCheckConnectionTryAgain;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Window'**
  String get window;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get selectAll;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get help;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'About MBSketch'**
  String get aboutMbsketch;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'What’s New'**
  String get whatSNew;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get file;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get view;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'light'**
  String get light;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'dark'**
  String get darkModeValueLabel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'system'**
  String get system;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Reference palette'**
  String get referencePalette;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Classic palette'**
  String get classicPalette;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Appearance preference was not saved. This session keeps your choice.'**
  String get appearancePreferenceNotSavedSessionKeepsChoice;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get newProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Open Project'**
  String get openProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Opened the cached copy. Use Open Project to reconnect the original file, or save a new copy.'**
  String get openedCachedCopyUseOpenProjectReconnectOriginalFileSaveNewCopy;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Update Project'**
  String get updateProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save a New Copy'**
  String get saveNewCopy;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Saving project…'**
  String get savingProjectStatus;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project updated'**
  String get projectUpdated;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project file changed outside MBSketch. Reopen it or save a new copy.'**
  String get projectFileChangedOutsideMbsketchReopenItSaveNewCopy;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not update the project. Reopen the file or save a new copy.'**
  String get couldNotUpdateProjectReopenFileSaveNewCopy;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project saved, but the recent projects list could not be updated.'**
  String get projectSavedButRecentProjectsListCouldNotUpdated;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save Project'**
  String get saveProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Close Project'**
  String get closeProject;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get redo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Element outlines overlap on visible pixels. Review Isolate element before converting; shared pixels must belong to one element only.'**
  String
  get elementOutlinesOverlapOnVisiblePixelsReviewIsolateElementBeforeConvertingShared;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Isolate element'**
  String get isolateElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview isolated element'**
  String get previewIsolatedElement;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Outline only this element. Close each outline, then add separate outlines for disconnected details. Existing pixels are preserved; nearby objects stay outside.'**
  String
  get outlineOnlyElementCloseEachOutlineThenAddSeparateOutlinesDisconnectedDetails;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Close outline'**
  String get closeOutline;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Undo outline'**
  String get undoOutline;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Redraw outlines'**
  String get redrawOutlines;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Apply isolation'**
  String get applyIsolation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Clear prompt'**
  String get clearPrompt;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Undo clear'**
  String get undoClear;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Clears the prompt and unapproved scenes; keeps the reference and approved artwork.'**
  String get clearsPromptUnapprovedScenesKeepsReferenceApprovedArtwork;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Prompt cleared. Visual reference and approved artwork are kept.'**
  String get promptClearedVisualReferenceApprovedArtworkKept;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not clear the draft. Saved artwork is unchanged.'**
  String get couldNotClearDraftSavedArtworkUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Cut'**
  String get cut;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get paste;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get group;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save image to device'**
  String get saveImageDevice;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Select an image first'**
  String get selectImageFirst;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Image saved'**
  String get imageSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Could not save image'**
  String get couldNotSaveImage;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Ungroup'**
  String get ungroup;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Copy Graphic'**
  String get copyGraphic;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Cut Graphic'**
  String get cutGraphic;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Paste Graphic'**
  String get pasteGraphic;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Create your next whiteboard animation'**
  String get createNextWhiteboardAnimation;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Automatically saved on this device'**
  String get automaticallySavedOnDevice;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Recent Projects'**
  String get recentProjects;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Recover {title}'**
  String recover(Object title);

  /// Number of scenes; intentional grammatical plural formatting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No scenes} =1{1 scene} other{{count} scenes}}'**
  String sceneCount(num count);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get libraryLabel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Search library'**
  String get searchLibrary;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Shapes'**
  String get shapes;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Graphics'**
  String get graphics;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get text;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get templates;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add Text'**
  String get addText;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Import SVG'**
  String get importSvg;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Character Speaking'**
  String get characterSpeaking;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Character Thinking'**
  String get characterThinking;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Character with Caption'**
  String get characterCaption;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Title Intro'**
  String get titleIntro;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Dart Learning: Async Generators'**
  String get dartLearningAsyncGenerators;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get action;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get actions;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get preview;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get exportLabel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Layers'**
  String get layers;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scene Settings'**
  String get sceneSettings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project Settings'**
  String get projectSettings;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Edit Text'**
  String get editText;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Delay (s)'**
  String get delayS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Duration (s)'**
  String get durationS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get width;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get height;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get fontSize;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Stroke width'**
  String get strokeWidth;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'X'**
  String get x;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Y'**
  String get y;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Board'**
  String get board;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'WhiteBoard'**
  String get whiteBoard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Blackboard'**
  String get blackboard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Greenboard'**
  String get greenboard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project title'**
  String get projectTitle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Canvas background'**
  String get canvasBackground;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio trim'**
  String get audioTrim;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Trim end (seconds)'**
  String get trimEndSeconds;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Use 0 to play to the end of the audio.'**
  String get use0PlayEndAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio trim end must follow its start.'**
  String get audioTrimEndMustFollowStart;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio volume'**
  String get audioVolume;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Remove audio'**
  String get removeAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Camera and voice'**
  String get cameraVoice;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Format and drawing'**
  String get formatDrawing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Transitions and audio'**
  String get transitionsAudio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Decrease stroke width'**
  String get decreaseStrokeWidth;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Increase stroke width'**
  String get increaseStrokeWidth;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Drawing background'**
  String get drawingBackground;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get white;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get black;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get green;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Default board'**
  String get defaultBoard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Transparent'**
  String get transparent;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Solid color'**
  String get solidColor;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Notebook'**
  String get notebook;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Graph paper'**
  String get graphPaper;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Cream'**
  String get cream;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Chalkboard'**
  String get chalkboard;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Soft gradient'**
  String get softGradient;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Warm white'**
  String get warmWhite;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Blueprint'**
  String get blueprint;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Kraft'**
  String get kraft;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get darkModeLabel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Linen'**
  String get linen;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Branded paper'**
  String get brandedPaper;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Soft paper'**
  String get softPaper;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Show my logo in snapshots'**
  String get showMyLogoSnapshots;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Applies to saved snapshots only. Videos do not include a personal logo.'**
  String get appliesSavedSnapshotsOnlyVideosDoNotIncludePersonalLogo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Bottom right'**
  String get bottomRight;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Bottom left'**
  String get bottomLeft;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Top right'**
  String get topRight;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Top left'**
  String get topLeft;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Paper fills the canvas. Artwork keeps its original colors.'**
  String get paperFillsCanvasArtworkKeepsOriginalColors;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Checkerboard is a preview guide only. Export ProRes 4444 MOV for Final Cut, or PNG frames to keep transparency. MP4 cannot retain alpha.'**
  String get checkerboardPreviewGuideOnlyExportProRes4444MovFinalCutPng;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Aspect Ratio'**
  String get aspectRatio;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'YouTube · 1920 × 1080'**
  String get youTube19201080;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Shorts / Reels / TikTok · 1080 × 1920'**
  String get shortsReelsTikTok10801920;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Square · 1080 × 1080'**
  String get square10801080;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Entrance Style'**
  String get entranceStyle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Hand Drawn'**
  String get handDrawn;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Fade In'**
  String get fade;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pop In'**
  String get pop;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Hand Style'**
  String get handStyle;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Light Skin'**
  String get lightSkin;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Dark Skin'**
  String get darkSkin;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Cartoon'**
  String get cartoon;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scrap Book'**
  String get scrapBook;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get noneLabel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get custom;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose PNG hand'**
  String get choosePngHand;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Change PNG hand'**
  String get changePngHand;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scene Transition'**
  String get sceneTransition;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Outgoing Transition'**
  String get outgoingTransition;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Crossfade'**
  String get crossfadeLabel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Wipe'**
  String get wipeLabel;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Inherit'**
  String get inherit;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Transition duration (s)'**
  String get transitionDurationS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Background Music'**
  String get backgroundMusicHeading;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scene Voiceover'**
  String get sceneVoiceover;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Scene name'**
  String get sceneName;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add Camera Effect'**
  String get addCameraEffect;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Camera Effect'**
  String get cameraEffect;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Camera {start}s → {end}s'**
  String cameraTimeRange(Object start, Object end);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Start frame · drag to set focus'**
  String get startFrameDragSetFocus;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'End frame · drag to set focus'**
  String get endFrameDragSetFocus;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Start time (s)'**
  String get startTimeS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'End time (s)'**
  String get endTimeS;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Start focus X'**
  String get startFocusX;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Start focus Y'**
  String get startFocusY;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'End focus X'**
  String get endFocusX;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'End focus Y'**
  String get endFocusY;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Start zoom'**
  String get startZoom;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'End zoom'**
  String get endZoom;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Easing'**
  String get easing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Linear'**
  String get linear;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Ease In'**
  String get easeIn;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Ease Out'**
  String get easeOut;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Ease In Out'**
  String get easeInOut;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Trim start (seconds)'**
  String get trimStartSeconds;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Trim end (0 = full track)'**
  String get trimEnd0FullTrack;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Volume {value}%'**
  String volumePercent(Object value);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get unsavedChanges;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save unsaved changes'**
  String get saveUnsavedChanges;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save the video annotation document before leaving?'**
  String get saveVideoAnnotationDocumentBeforeLeaving;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'New edits are still unsaved.'**
  String get newEditsStillUnsaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Open video annotation document'**
  String get openVideoAnnotationDocument;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video document could not be opened.'**
  String get videoDocumentCouldNotOpened;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Locate original video'**
  String get locateOriginalVideo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Locate the original video. Its content will be verified before reopening.'**
  String get locateOriginalVideoContentWillVerifiedBeforeReopening;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save video document as…'**
  String get saveVideoDocumentAs;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Video document could not be saved. The previous file is unchanged.'**
  String get videoDocumentCouldNotSavedPreviousFileUnchanged;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save your project before closing?'**
  String get saveProjectBeforeClosing;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Project saved'**
  String get projectSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add a graphic before exporting.'**
  String get addGraphicBeforeExporting;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Export cancelled'**
  String get exportCancelledStatus;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Export saved'**
  String get exportSaved;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Exporting video'**
  String get exportingVideo;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Cancel export'**
  String get cancelExport;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'MP4 video · H.264 · 30 fps'**
  String get mp4VideoH26430Fps;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'MOV · ProRes 4444 · Alpha · 30 fps'**
  String get movProRes4444Alpha30Fps;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'PNG frame sequence · ZIP · 30 fps'**
  String get pngFrameSequenceZip30Fps;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Transparent background: choose MOV for Final Cut or PNG frames. MP4 does not preserve transparency.'**
  String get transparentBackgroundChooseMovFinalCutPngFramesMp4DoesNotPreserve;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Font imported'**
  String get fontImported;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Import original font (TTF / OTF)'**
  String get importOriginalFontTtfOtf;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Camera end must follow its start.'**
  String get cameraEndMustFollowStart;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add Scene'**
  String get addSceneMenuAction;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Delete Scene'**
  String get deleteScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Duplicate Scene'**
  String get duplicateScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Preview Scene'**
  String get previewScene;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Save as Template'**
  String get saveAsTemplate;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Stop Preview'**
  String get stopPreviewMenuAction;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Back to editor'**
  String get backEditor;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add background music'**
  String get addBackgroundMusic;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Add scene voiceover'**
  String get addSceneVoiceover;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Timeline Zoom In'**
  String get timelineZoom;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Timeline Zoom Out'**
  String get timelineZoomOut;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Zoom In'**
  String get zoom;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Zoom Out'**
  String get zoomOut;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Zoom to Fit'**
  String get zoomFit;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Zoom to Selection'**
  String get zoomSelection;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Align Left'**
  String get alignLeft;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Align Center'**
  String get alignCenter;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Move to Top'**
  String get moveTop;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Move to Bottom'**
  String get moveBottom;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Lock / unlock'**
  String get lockUnlock;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Show / hide'**
  String get showHide;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Rename library item'**
  String get renameLibraryItem;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get enterName;

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Manage {name}'**
  String manage(Object name);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Startup failed: {error}'**
  String startupFailed(Object error);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Recovery save failed: {error}'**
  String recoverySaveFailed(Object error);

  /// Preserved legacy interface message.
  ///
  /// In en, this message translates to:
  /// **'Audio: {error}'**
  String audio(Object error);

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Quick presets'**
  String get quickPresets;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose a destination or edit dimensions'**
  String get chooseDestinationEditDimensions;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Swap dimensions'**
  String get swapDimensions;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Frame rate · progressive'**
  String get frameRateProgressive;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Resolution changes keep drawing coordinates. A different aspect ratio changes the visible canvas.'**
  String
  get resolutionChangesKeepDrawingCoordinatesDifferentAspectRatioChangesVisibleCanvas;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Transparency requires ProRes 4444 / 4444 XQ.'**
  String get transparencyProResCodecRequirement;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose the format that fits your next step.'**
  String get chooseFormatFitsNextStep;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Ready to share on social media or play on most devices.'**
  String get readyShareOnSocialMediaPlayOnMostDevices;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Compact video • Includes audio'**
  String get compactVideoIncludesAudio;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'MP4 cannot preserve transparency. Choose MOV or PNG.'**
  String get mp4CannotPreserveTransparencyChooseMovPng;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Unavailable on this platform.'**
  String get exportUnavailableOnPlatform;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'High-quality video for editing in Final Cut and other editors.'**
  String get highQualityVideoEditingFinalCutOtherEditors;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Transparent background • Includes audio'**
  String get transparentBackgroundIncludesAudio;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Editing quality • Larger file • Includes audio'**
  String get editingQualityLargerFileIncludesAudio;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose ProRes 4444 in Project Settings for alpha.'**
  String get chooseProRes4444ProjectSettingsAlpha;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'PNG frames · ZIP'**
  String get pngFramesZip;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'A numbered image sequence for compositing and animation workflows.'**
  String get numberedImageSequenceCompositingAnimationWorkflows;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Preserves transparency • No audio'**
  String get preservesTransparencyNoAudio;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Lossless images • No audio'**
  String get losslessImagesNoAudio;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'You’ll choose the file name and destination after rendering.'**
  String get youLlChooseFileNameDestinationAfterRendering;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Start export'**
  String get startExport;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Rendering your project frames…'**
  String get renderingProjectFrames;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Finalizing the export file…'**
  String get finalizingExportFile;

  /// Preserved context-specific inline interface message.
  ///
  /// In en, this message translates to:
  /// **'Choose where to save when rendering is complete.'**
  String get chooseWhereSaveWhenRenderingComplete;

  /// Approved static interface wording discovered during the typed migration.
  ///
  /// In en, this message translates to:
  /// **'Stroke color'**
  String get strokeColor;

  /// Approved static interface wording discovered during the typed migration.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// Approved static interface wording discovered during the typed migration.
  ///
  /// In en, this message translates to:
  /// **'Full HD'**
  String get fullHd;

  /// Language label selected through a typed UI branch.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get arabicLanguage;

  /// Language label selected through a typed UI branch.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get englishLanguage;

  /// App information loading screen status.
  ///
  /// In en, this message translates to:
  /// **'Loading app information…'**
  String get loadingAppInfo;

  /// App information loading screen status.
  ///
  /// In en, this message translates to:
  /// **'Could not load app information. Please try again.'**
  String get appInfoLoadFailed;

  /// Pause failed before sending a director request.
  ///
  /// In en, this message translates to:
  /// **'Could not pause audio. Your draft is unchanged. Try again.'**
  String get directorPauseFailed;

  /// Editable initial name for a new project.
  ///
  /// In en, this message translates to:
  /// **'Untitled Project'**
  String get untitledProject;

  /// Font picker warning when device or saved font discovery fails.
  ///
  /// In en, this message translates to:
  /// **'Some font lists could not be refreshed.'**
  String get fontCatalogRefreshFailed;

  /// Local read-only MCP connection controls and setup.
  ///
  /// In en, this message translates to:
  /// **'MCP server'**
  String get mcpServer;

  /// Local read-only MCP connection controls and setup.
  ///
  /// In en, this message translates to:
  /// **'Sharing enabled'**
  String get mcpRunning;

  /// Local read-only MCP connection controls and setup.
  ///
  /// In en, this message translates to:
  /// **'Tools • MCP'**
  String get mcpTools;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get mcpStart;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Local apps can read unsaved changes. Your assistant may send data to a remote model. Disconnect or close the project to revoke access.'**
  String get mcpDisclosure;

  /// Local read-only MCP connection controls and setup.
  ///
  /// In en, this message translates to:
  /// **'Could not start the local server. Try again.'**
  String get mcpFailed;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Paste the command first. Copy the token, then press Return in Terminal. Clear the clipboard afterwards.'**
  String get mcpInstructions;

  /// Local read-only MCP connection controls and setup.
  ///
  /// In en, this message translates to:
  /// **'Copy private token'**
  String get mcpCopyToken;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Also share layer names, hidden and visible text, layout, camera and audio timing, and rendered frames.'**
  String get mcpVisualDisclosure;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Scenes & frames'**
  String get mcpVisualStart;

  /// First successful read through the local Codex bridge.
  ///
  /// In en, this message translates to:
  /// **'Connection verified. The assistant bridge read the project overview.'**
  String get mcpVerified;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Ask “Describe my open MBSketch project.” If tools are missing, open MBSketch MCP Setup, select this assistant and restart it.'**
  String get mcpDesktop;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Terminal'**
  String get mcpTerminal;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Choose an assistant'**
  String get mcpConnect;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Project overview'**
  String get mcpSummary;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Scene and selection IDs, counts, timing and canvas size.'**
  String get mcpSummaryDetails;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get mcpChoose;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get mcpOff;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get mcpOnline;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get mcpStarting;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Current project'**
  String get mcpProject;

  /// Desktop MCP client name
  ///
  /// In en, this message translates to:
  /// **'Claude'**
  String get mcpClaude;

  /// Desktop MCP client name
  ///
  /// In en, this message translates to:
  /// **'Cursor'**
  String get mcpCursor;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Ask before editing'**
  String get mcpAsk;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Full access'**
  String get mcpFull;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Inspect scenes and frames without editing.'**
  String get mcpReadHint;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Review each change to timing, pen, strokes or hand.'**
  String get mcpAskHint;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Apply timing, pen, stroke and hand changes immediately with Undo.'**
  String get mcpFullHint;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Advanced settings'**
  String get mcpAdvanced;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Review drawing duration'**
  String get mcpReview;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Project duration in seconds'**
  String get mcpTiming;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get mcpBefore;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get mcpAfter;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Times are in seconds. Later layers may shift. This request expires in five minutes.'**
  String get mcpReviewHint;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Local apps running as you may also request changes. Full access applies them without confirmation.'**
  String get mcpWriteWarning;

  /// MCP access and local edit review
  ///
  /// In en, this message translates to:
  /// **'Preview at'**
  String get mcpPreviewTime;

  /// MCP stroke review
  ///
  /// In en, this message translates to:
  /// **'Review pen and strokes'**
  String get mcpInkReview;

  /// MCP stroke review
  ///
  /// In en, this message translates to:
  /// **'Change hand for all scenes'**
  String get mcpHandReview;

  /// MCP stroke review
  ///
  /// In en, this message translates to:
  /// **'Pen travel between strokes (artwork units)'**
  String get mcpTravel;

  /// MCP stroke review
  ///
  /// In en, this message translates to:
  /// **'Only the selected drawing changes. The request expires in five minutes.'**
  String get mcpStrokeHint;

  /// MCP stroke review
  ///
  /// In en, this message translates to:
  /// **'The new hand applies to the whole project. The request expires in five minutes.'**
  String get mcpHandHint;

  /// MCP stroke review
  ///
  /// In en, this message translates to:
  /// **'Stroke order and direction'**
  String get mcpRoute;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Codex'**
  String get mcpClient;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Local endpoint'**
  String get mcpEndpoint;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get mcpStop;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Read only'**
  String get mcpReadOnly;

  /// MCP connection panel in the editor.
  ///
  /// In en, this message translates to:
  /// **'Could not copy to the clipboard. Try again.'**
  String get mcpCopyFailed;

  /// Retained ink controls in project drawing settings.
  ///
  /// In en, this message translates to:
  /// **'Pen style'**
  String get penInkStyle;

  /// Retained ink controls in project drawing settings.
  ///
  /// In en, this message translates to:
  /// **'Pressure strength'**
  String get penInkStrength;

  /// Retained ink controls in project drawing settings.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get penInkClassic;

  /// Retained ink controls in project drawing settings.
  ///
  /// In en, this message translates to:
  /// **'Pencil'**
  String get penInkPencil;

  /// Retained ink controls in project drawing settings.
  ///
  /// In en, this message translates to:
  /// **'Marker'**
  String get penInkMarker;

  /// Retained ink controls in project drawing settings.
  ///
  /// In en, this message translates to:
  /// **'Ballpoint'**
  String get penInkBallpoint;

  /// Retained ink controls in project drawing settings.
  ///
  /// In en, this message translates to:
  /// **'Brush'**
  String get penInkBrush;

  /// Project drawing settings for retaining pressure ink.
  ///
  /// In en, this message translates to:
  /// **'Keep pen pressure after drawing'**
  String get retainPressureInk;

  /// Project drawing settings for retaining pressure ink.
  ///
  /// In en, this message translates to:
  /// **'Keep variations in line width and ink opacity in guided writing and pen strokes.'**
  String get retainPressureInkHint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
