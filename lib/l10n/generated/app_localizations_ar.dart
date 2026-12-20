// Preserve intentional ARB bidi isolation controls in generated translations.
// ignore_for_file: text_direction_code_point_in_literal

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get bringIdeasLifeOneStrokeAtTime =>
      'حوّل أفكارك إلى رسوم تنبض بالحياة، ضربة قلم في كل مرة.';

  @override
  String get version => 'الإصدار';

  @override
  String get build => 'البناء';

  @override
  String get workspaceVisualStorytelling => 'مساحة لرواية أفكارك بالرسم';

  @override
  String
  get createWhiteboardAnimationsDrawingsTextScenesAudioPreviewStoryExportItOne =>
      'أنشئ فيديوهات السبورة باستخدام الرسومات والنصوص والمشاهد والصوت، وعاين قصتك ثم صدّرها من مساحة عمل واحدة.';

  @override
  String get exploreReleaseCompleteRecordedHistory =>
      'تصفّح إضافات هذا الإصدار وكل الإصدارات الموثقة.';

  @override
  String get openSourceLicenses => 'تراخيص المصادر المفتوحة';

  @override
  String get mbsketchLicensedUnderAgpl30SomeBundledAssetsAlsoAppearOpen =>
      'MBSketch مرخّص بموجب AGPL-3.0. تظهر بعض الأصول المرفقة أيضًا في OpenDoodler. راجع إشعارات الطرف الثالث للاطّلاع على الإسناد.';

  @override
  String get builtFlutterSourceNoticesAvailableOpenSourceLicenses =>
      'مبني باستخدام Flutter. إشعارات المصدر متاحة ضمن تراخيص المصادر المفتوحة.';

  @override
  String get currentRelease => 'الإصدار الحالي';

  @override
  String get releaseArchive => 'أرشيف الإصدارات';

  @override
  String
  get recordWhatChangedInstallingOlderVersionRequiresSavedBuildSourceRevision =>
      'سجل لما تغيّر في كل إصدار. تثبيت إصدار أقدم يحتاج ملف تثبيته المحفوظ أو نسخة الكود الخاصة به.';

  @override
  String get installedRelease => 'الإصدار المثبّت';

  @override
  String get viewChanges => 'عرض التغييرات';

  @override
  String get versionInformationUnavailable => 'معلومات الإصدار غير متاحة.';

  @override
  String get releaseNotesInstalledBuildUnavailable =>
      'ملاحظات التحديث للنسخة المثبّتة غير متاحة.';

  @override
  String get releaseHistoryUnavailable => 'سجل الإصدارات غير متاح.';

  @override
  String get exportSaveDialogAlreadyOpen => 'يوجد حوار حفظ تصدير مفتوح بالفعل.';

  @override
  String get temporaryExportUnavailableExportAgain =>
      'ملف التصدير المؤقت غير متاح. أعد التصدير.';

  @override
  String get chooseDestinationOutsideTemporaryExport =>
      'اختر مكان حفظ خارج مجلد التصدير المؤقت.';

  @override
  String get couldNotSaveExportChooseAnotherDestinationTryAgain =>
      'تعذر حفظ التصدير. اختر مكانًا آخر وحاول مجددًا.';

  @override
  String get fileSavingUnavailableTryAgain =>
      'حفظ الملفات غير متاح. حاول مجددًا.';

  @override
  String get couldNotCompleteExportTryAgainChooseAnotherFormat =>
      'تعذر إكمال التصدير. حاول مجددًا أو اختر صيغة أخرى.';

  @override
  String get mp4DoesNotPreserveTransparencyChooseProRes4444MovPngFrames =>
      'صيغة MP4 لا تحفظ الشفافية. اختر MOV بترميز ProRes 4444 أو إطارات PNG.';

  @override
  String get transparencyRequiresProRes44444444Xq =>
      'الشفافية تتطلب ProRes 4444 أو 4444 XQ.';

  @override
  String get savingExport => 'جارٍ حفظ التصدير';

  @override
  String get exportDownloadStarted => 'بدأ تنزيل الملف المصدّر';

  @override
  String get temporaryExportFilesCouldNotRemoved =>
      'تعذر حذف ملفات التصدير المؤقتة.';

  @override
  String get exportPreferencesCouldNotSaved => 'تعذر حفظ تفضيلات التصدير.';

  @override
  String get invalidLibraryRenameRecoveryData =>
      'بيانات استرجاع تغيير اسم عنصر المكتبة غير صالحة.';

  @override
  String get enterSixEightHexDigits => 'أدخل ست أو ثماني خانات لكود HEX.';

  @override
  String get couldNotLoadMoreGraphicsTryAgain =>
      'تعذر تحميل المزيد من الرسومات. حاول مرة أخرى.';

  @override
  String get sceneSettingsChangedReopenDialogReviewLatestValues =>
      'تغيرت إعدادات المشهد. افتح الحوار مجددًا لمراجعة القيم الحالية.';

  @override
  String get savedGenerationSession => 'جلسة توليد محفوظة';

  @override
  String generationStageValue(Object stage) {
    return 'المرحلة: $stage';
  }

  @override
  String completedImagesReviewPlanningRequests(Object images, Object turns) {
    return 'الصور المكتملة: $images. طلبات المراجعة والتخطيط: $turns.';
  }

  @override
  String get resumeSavedGeneration => 'استكمال التوليد المحفوظ';

  @override
  String get startNewGeneration => 'بدء توليد جديد';

  @override
  String diagnosticCode(Object code) {
    return 'رمز التشخيص: $code';
  }

  @override
  String get imageGeneration => 'توليد الصورة';

  @override
  String get checkingGeneratedImage => 'فحص الصورة المُولّدة';

  @override
  String get visualReview => 'المراجعة البصرية';

  @override
  String get repairPlanning => 'تخطيط التصحيح';

  @override
  String get preparingReviewedImage => 'تجهيز الصورة المُراجعة';

  @override
  String get savingImageCandidate => 'حفظ الصورة المقترحة';

  @override
  String get checkingSavingGeneratedImage =>
      'جارٍ فحص الصورة المُولّدة وحفظها…';

  @override
  String get savingReviewedImageCandidate =>
      'جارٍ حفظ الصورة المقترحة بعد مراجعتها…';

  @override
  String
  get generationConnectionInterruptedSavedSessionCanContinueLastCompletedStage =>
      'انقطع اتصال التوليد. يمكن استكمال الجلسة المحفوظة من آخر مرحلة مكتملة.';

  @override
  String
  get generationStageTimedOutCompletedImagesReviewsSavedResumeSessionContinue =>
      'انتهت مهلة مرحلة التوليد. الصور والمراجعات المكتملة محفوظة؛ استكمل الجلسة للمتابعة.';

  @override
  String get generationAccountNeedsAttentionSignAgainThenResumeSavedSession =>
      'حساب التوليد يحتاج إجراءً منك. سجّل الدخول مجددًا ثم استكمل الجلسة المحفوظة.';

  @override
  String get generationAccountLimitReachedResumeSavedSessionAfterLimitResets =>
      'وصل حساب التوليد إلى حد الاستخدام. استكمل الجلسة المحفوظة بعد تجدد الحد.';

  @override
  String
  get aiResponseStillInvalidAfterAutomaticRepairImageCompletedStagesSavedResume =>
      'ما زال رد الذكاء الاصطناعي غير صالح بعد التصحيح التلقائي. الصورة والمراحل المكتملة محفوظة؛ استكمل لإعادة محاولة هذه المرحلة.';

  @override
  String
  get serviceRejectedGenerationRequestCompletedStagesSavedCheckModelRequestBeforeStarting =>
      'رفضت الخدمة طلب التوليد. المراحل المكتملة محفوظة. راجع النموذج والطلب قبل البدء مجددًا.';

  @override
  String get imageServiceReturnedUnreadableImageCompletedSessionStagesSaved =>
      'أرجعت خدمة الصور صورة غير قابلة للقراءة. مراحل الجلسة المكتملة محفوظة.';

  @override
  String
  get generationSessionCouldNotSavedCheckAvailableStorageAccessThenRetryApproved =>
      'تعذر حفظ جلسة التوليد. راجع مساحة التخزين والصلاحيات ثم أعد المحاولة. الرسومات المعتمدة لم تتغير.';

  @override
  String
  get savedGenerationSessionDamagedStartNewGenerationPreserveItSeparatelyRetryApproved =>
      'جلسة التوليد المحفوظة تالفة. ابدأ توليدًا جديدًا للاحتفاظ بها منفصلة وإعادة المحاولة. الرسومات المعتمدة لم تتغير.';

  @override
  String
  get sceneReferencesAccountModelChangedStartNewGenerationPreviousSessionCannotReplace =>
      'تغير المشهد أو المراجع أو الحساب أو النموذج. ابدأ توليدًا جديدًا؛ لا يمكن للجلسة السابقة استبدال الرسومات التي تغيرت.';

  @override
  String
  get generationSessionAlreadyActiveAnotherWindowWaitItFinishStopItThere =>
      'جلسة التوليد تعمل بالفعل في نافذة أخرى. انتظر اكتمالها أو أوقفها هناك.';

  @override
  String
  get savedGenerationSessionReachedRequestLimitCompletedWorkPreservedStartNewGeneration =>
      'وصلت جلسة التوليد المحفوظة إلى حد الطلبات. العمل المكتمل محفوظ؛ ابدأ توليدًا جديدًا صراحةً للمحاولة مجددًا.';

  @override
  String get generationStoppedSavedSessionCanContinueLastCompletedStage =>
      'توقف التوليد. يمكن استكمال الجلسة المحفوظة من آخر مرحلة مكتملة.';

  @override
  String
  get automaticRepairCouldNotResolveAllVisualDifferencesImagesReviewHistorySaved =>
      'لم ينجح التصحيح التلقائي في معالجة كل الاختلافات البصرية. الصور وسجل المراجعات محفوظة.';

  @override
  String
  get generationStageFailedUnexpectedlyDiagnosticCodeCompletedSessionStagesSaved =>
      'فشلت مرحلة التوليد بشكل غير متوقع. رمز التشخيص والمراحل المكتملة محفوظة.';

  @override
  String
  get independentAnimationCouldNotVerifiedCompletedPreparationSavedRetryContinueApprovedArtwork =>
      'تعذر التحقق من استقلال العناصر في الحركة. التجهيز المكتمل محفوظ؛ أعد المحاولة للاستكمال. الرسومات المعتمدة لم تتغير.';

  @override
  String get connectorsCannotSeparatedSafelyArtworkOriginalUnchanged =>
      'لا يمكن فصل الأسهم عن هذه الرسمة بأمان. الأصل لم يتغير.';

  @override
  String get couldNotSeparateArtworkOriginalUnchangedRetryAnalysis =>
      'تعذر فصل عناصر الرسمة. الأصل لم يتغير؛ أعد التحليل.';

  @override
  String get selectOneReferenceArtworkSeparateConnectors =>
      'حدد رسمة مرجعية واحدة لفصل أسهمها.';

  @override
  String get reviewIndependentElementTiming => 'مراجعة توقيت العناصر المستقلة';

  @override
  String get projectChangedReopenArtworkSeparation =>
      'تغير المشروع. أعد فتح فصل العناصر.';

  @override
  String get separateElementsIndependentTiming =>
      'فصل العناصر لتوقيت كل عنصر مستقلاً';

  @override
  String
  get extractEachArrowIntoOwnElementUsingOriginalPixelsReviewBeforeApplying =>
      'استخرج كل سهم كعنصر مستقل من بكسلات الأصل. راجع النتيجة قبل التطبيق؛ التراجع يعيد الأصل.';

  @override
  String get analyzeElementSeparation => 'تحليل فصل العناصر';

  @override
  String get applySeparation => 'تطبيق الفصل';

  @override
  String get connectionsAddedAsSeparateEditableElementsWhenPreparingScene =>
      'الأسهم تُضاف كعناصر مستقلة قابلة للتعديل عند تجهيز المشهد.';

  @override
  String get separatingCompleteSubjects => 'فصل العناصر المكتملة…';

  @override
  String get reviewingIndependentSourceElements =>
      'مراجعة استقلال عناصر الرسم الأصلي…';

  @override
  String get convertingCompletedElements => 'تحويل العناصر المكتملة…';

  @override
  String get preparingIndependentNativeConnectors =>
      'تجهيز الأسهم كعناصر مستقلة…';

  @override
  String get correctingIsolatedSceneDraft => 'تصحيح مسودة المشهد المعزولة…';

  @override
  String get reviewingConnectedScene => 'مراجعة المشهد بعد إضافة الأسهم…';

  @override
  String
  get manualSourceRegionsPreservedIndependentAnimationNeedsReviewedNewArrangementBeforeScene =>
      'مناطق الرسم اليدوية محفوظة. يحتاج المشهد إلى تكوين جديد مُراجع قبل إضافته بعناصر مستقلة للحركة.';

  @override
  String get defaultLabel => 'الافتراضي';

  @override
  String get loadingDefaultStyle => 'جارٍ تحميل الأسلوب الافتراضي…';

  @override
  String builtStyleReferences(Object count) {
    return 'أسلوب مدمج · $count صور مرجعية';
  }

  @override
  String get customizeCopy => 'تخصيص نسخة';

  @override
  String copyOfName(Object name) {
    return 'نسخة من $name';
  }

  @override
  String get couldNotLoadBuiltStyleSavedProfilesStillAvailable =>
      'تعذر تحميل الأسلوب المدمج. بروفايلاتك المحفوظة ما زالت متاحة.';

  @override
  String get addReferenceImagesProfileBeforeUsingItImageGeneration =>
      'أضف صورًا مرجعية إلى البروفايل قبل استخدامه لتوليد الصور.';

  @override
  String
  get aiReferenceProfilesUseImageArtworkChooseSingleReferenceEnableTechnicalTeaching =>
      'بروفايلات المرجع تستخدم رسومات مُولّدة كصور. اختر مرجعًا منفردًا لتفعيل تكوينات الشرح التقني القابلة للتحرير.';

  @override
  String get designProfiles => 'بروفايلات التصميم';

  @override
  String
  get profilesIncludeFontsDrawingStyleAiReferenceImagesUsingProfileAffectsNext =>
      'البروفايل يجمع الخطوط وأسلوب الرسم وصور مرجع الذكاء الاصطناعي. اختياره يؤثر على الخطة الجديدة، مع الحفاظ على الرسومات والتعديلات اليدوية الموجودة.';

  @override
  String get couldNotLoadSaveProfilesSavedCatalogKept =>
      'تعذر تحميل البروفايلات أو حفظها. تم الحفاظ على المكتبة المحفوظة.';

  @override
  String get newProfile => 'بروفايل جديد';

  @override
  String get saveCurrentDesignAsProfile => 'حفظ التصميم الحالي كبروفايل';

  @override
  String get editDesignProfile => 'تعديل بروفايل التصميم';

  @override
  String get profileName => 'اسم البروفايل';

  @override
  String get aiDrawingDirection => 'توجيه رسم الذكاء الاصطناعي';

  @override
  String
  get referenceImagesGuideIllustrationStyleNotSubjectsWordingVectorDrawingPreservesEditable =>
      'صور المرجع توجه أسلوب الرسم، وليس الموضوعات أو النصوص. الرسم المتجه يحافظ على المسارات القابلة للتحرير؛ والخامات تحتاج توليد صور.';

  @override
  String get whatFollowReference => 'ما الذي يُتّبع من هذا المرجع';

  @override
  String get addAiReferenceImage => 'إضافة صورة مرجع للذكاء الاصطناعي';

  @override
  String get couldNotSaveValidateProfileEditsKeptCheckNameImagesStorageThen =>
      'تعذر حفظ البروفايل أو التحقق منه. تعديلاتك محفوظة في النافذة. راجع الاسم والصور والتخزين ثم أعد المحاولة.';

  @override
  String get clearNextPlanProfile => 'إلغاء بروفايل الخطة الجديدة';

  @override
  String get profileSelectedNextPlanExistingArtworkManualEditsUnchanged =>
      'تم اختيار البروفايل للخطة الجديدة. الرسومات والتعديلات اليدوية الموجودة لم تتغير.';

  @override
  String get aiConnectionCannotSendMultipleReferenceImagesSavedWorkUnchanged =>
      'اتصال الذكاء الاصطناعي الحالي لا يدعم إرسال عدة صور مرجعية. لم يتغير العمل المحفوظ.';

  @override
  String
  get savedPreparationDoesNotMatchCurrentOperationContextItKeptRestoreMatching =>
      'التحضير المحفوظ لا يطابق سياق العملية الحالية. تم الاحتفاظ به. استعد المدخلات المطابقة أو ابدأ عملية جديدة صراحةً.';

  @override
  String get restoringPendingPreparationReview =>
      'استعادة التحضير المعلّق لإجراء المراجعة…';

  @override
  String
  get generationStoppedAtOperationBudgetReservedRequestsRemainCountedIncludingCancelledUncertain =>
      'توقف التوليد عند ميزانية العملية. تظل الطلبات المحجوزة محسوبة، بما فيها الملغاة أو غير معروفة النتيجة.';

  @override
  String
  get currentScenePlanCannotFinishWithinRemainingOperationBudgetPlanningRequestsAlready =>
      'لا يمكن إكمال خطة المشاهد الحالية بالميزانية المتبقية. طلبات التخطيط محسوبة بالفعل. لم يُرسل طلب جديد عند نقطة الفحص هذه.';

  @override
  String get operationBudgetCouldNotVerifiedNoNewGenerationRequestSent =>
      'تعذر التحقق من ميزانية العملية. لم يُرسل طلب توليد جديد.';

  @override
  String
  get accountModelOperationInputChangedStartNewOperationExplicitlyBeforeContinuingPrevious =>
      'تغيّر الحساب أو النموذج أو مدخل العملية. ابدأ عملية جديدة صراحةً للمتابعة؛ وتظل الطلبات السابقة محسوبة.';

  @override
  String get operationRequestLimits => 'حدود طلبات العملية';

  @override
  String get textVisionRequests => 'طلبات النص والتحليل البصري';

  @override
  String get imageRequests => 'طلبات الصور';

  @override
  String get enterValidWholeRequestLimits =>
      'أدخل حدودًا صحيحة للطلبات بأعداد كاملة.';

  @override
  String get startNewOperation => 'بدء عملية جديدة';

  @override
  String
  get limitsCountGenerationRequestsNotMoneyTokensFailuresCancellationsUncertainResultsRemain =>
      'الحدود لعدد طلبات التوليد، وليست مبلغًا أو عدد رموز. يظل الفشل والإلغاء والنتائج غير المعروفة محسوبًا. رفع الحد يسمح بطلبات إضافية لهذه العملية.';

  @override
  String operationRequestsTextImages(
    Object text,
    Object textLimit,
    Object images,
    Object imageLimit,
  ) {
    return 'طلبات العملية: النص $text/$textLimit، الصور $images/$imageLimit';
  }

  @override
  String get newOperationStartsOnNextRequestPreviousReservationsRemainHistory =>
      'تبدأ العملية الجديدة عند الطلب التالي. تبقى الحجوزات السابقة محفوظة في السجل.';

  @override
  String
  get planningUsesRequestsTooSceneStructureRequestMinimumUnknownUntilPlanningFinishes =>
      'التخطيط يستهلك طلبات أيضًا. لا يُعرف تقسيم المشاهد والحد الأدنى للطلبات قبل اكتمال التخطيط؛ وقد تحتاج الإعادات والإصلاحات المزيد.';

  @override
  String
  minimumRemainingTextRequestsIfUnknownBoardsNeedIllustrationsKnownImagesRetries(
    Object minimum,
    Object illustrated,
    Object images,
  ) {
    return 'الحد الأدنى المتبقي: $minimum طلبًا نصيًا؛ و$illustrated إذا احتاجت اللوحات غير المحددة رسومات مصورة. الصور المعروفة: $images. الإعادات والإصلاحات إضافية.';
  }

  @override
  String
  get technicalScenesAlreadyContainEditableElementsImageBoardsSeparatedConvertedAsNeeded =>
      'المشاهد التقنية تحتوي عناصر قابلة للتحرير بالفعل. اللوحات المصورة تُفصل وتُجهز عند الحاجة، مع استخدام العمل المكتمل دون إعادته.';

  @override
  String get selectedCodeFontDoesNotCoverEveryCharacter =>
      'خط الكود المختار لا يدعم كل الحروف.';

  @override
  String
  get newVideosReuseVisualReferenceStudioTechnicalScenesKeepCodeLabelsEditable =>
      'الفيديوهات الجديدة تستخدم استوديو المرجع البصري. المشاهد التقنية تحافظ على كود ونصوص قابلة للتحرير، واللوحات المصورة تستخدم مرجعك البصري. الصوت المرفق يحدد توقيت المشاهد.';

  @override
  String get approveTechnicalScene => 'اعتماد المشهد التقني';

  @override
  String get technicalSceneCodeElementsRemainEditable =>
      'مشهد تقني — الكود والعناصر تظل قابلة للتحرير.';

  @override
  String get useTechnicalTeachingStylesNewScenes =>
      'استخدام ستايلات الشرح التقني للمشاهد الجديدة';

  @override
  String
  get configurationFilesDartCodeDeviceScreensDiagnosticsUseEditableTextExistingApproved =>
      'ملفات الإعدادات وكود Dart وشاشات الأجهزة والأخطاء تستخدم نصوصًا قابلة للتحرير، مع الاحتفاظ بالرسومات المعتمدة الموجودة.';

  @override
  String get eachSceneComposedApprovedIndependentlyThenAddedOrder =>
      'يتم تكوين كل مشهد واعتماده بشكل مستقل، ثم إضافته بالترتيب.';

  @override
  String get couldNotPrepareReadableTechnicalSceneSavedArtworkUnchanged =>
      'تعذر تجهيز مشهد تقني واضح القراءة. الرسومات المحفوظة لم تتغير.';

  @override
  String get nativeTechnicalArtworkNeedsReview =>
      'عناصر المشهد التقني تحتاج مراجعة.';

  @override
  String get technicalTeachingStylesCurrentlyRequire169Canvas =>
      'ستايلات الشرح التقني تحتاج حاليًا سبورة بنسبة 16:9.';

  @override
  String get technicalLayoutCannotFallBackImageLettering =>
      'لا يمكن استبدال النص التقني بكتابة مرسومة داخل صورة.';

  @override
  String get automaticPlanContainsInvalidBoardRoleUseOverviewDetail =>
      'خطة الإخراج تحتوي دور لوحة غير صالح. استخدم سبورة رئيسية أو لوحة شرح.';

  @override
  String get automaticPlanNeedsAtLeastOneBoard =>
      'خطة الإخراج تحتاج لوحة واحدة على الأقل.';

  @override
  String get automaticPlanRepeatsBoardKeyGiveEachDistinctBoardUniqueKey =>
      'خطة الإخراج تكرر معرّف لوحة. تحتاج كل لوحة مختلفة معرّفًا مستقلًا.';

  @override
  String get automaticPlanRefersUnknownBoardUseDeclaredBoardKey =>
      'خطة الإخراج تشير إلى لوحة غير معرّفة. استخدم معرّف لوحة موجودة في الخطة.';

  @override
  String get automaticPlanContainsUnusedBoardIncludeItNarrationRemoveIt =>
      'خطة الإخراج تحتوي لوحة غير مستخدمة. اربطها بجزء من الكلام أو احذفها من الخطة.';

  @override
  String
  get automaticPlanHasMultipleOverviewBoardsReuseOneOverviewBoardKeyThroughout =>
      'خطة الإخراج تحتوي أكثر من سبورة رئيسية. أعد استخدام نفس السبورة الرئيسية خلال الشرح.';

  @override
  String get automaticPlanNeedsOneSharedOverviewBoardMultipleDetailTopics =>
      'خطة الإخراج تحتاج سبورة رئيسية مشتركة لموضوعات الشرح المختلفة.';

  @override
  String get automaticPlanMustBeginOnSharedOverviewBoard =>
      'خطة الإخراج يجب أن تبدأ بالسبورة الرئيسية المشتركة.';

  @override
  String
  get automaticPlanSwitchesDetailTopicsWithoutReturningSharedOverviewAssignSpokenTransition =>
      'خطة الإخراج تنتقل بين موضوعات مختلفة دون الرجوع للسبورة الرئيسية. اربط جملة الانتقال بالسبورة قبل لوحة شرح الموضوع التالي.';

  @override
  String
  get saveOriginalBackupThenRebuildNarrationTimingReplaceOldDrawingsCamerasBetween =>
      'احفظ نسخة أصلية، ثم أعد بناء التوقيت واستبدل الرسومات والكاميرات القديمة بين أول وآخر تسجيل مختار. تُحفظ المشاهد خارج النطاق والصوت الأصلي، وتظل الرسومات المقفلة أو المخفية محمية.';

  @override
  String get checkingGeneratedArtworkIntegrity =>
      'جارٍ التحقق من سلامة الرسومات المولّدة…';

  @override
  String get connectingIllustratedTeachingUnits =>
      'جارٍ ربط وحدات الشرح المرسومة…';

  @override
  String get reviewingConnectedIllustration =>
      'جارٍ مراجعة لوحة الشرح بعد ربط عناصرها…';

  @override
  String get connectedIllustrationNeedsVisualReviewOriginalProjectKept =>
      'لوحة الشرح المرتبطة تحتاج مراجعة بصرية. تم الحفاظ على المشروع الأصلي.';

  @override
  String get invalidAutomaticIllustrationRelationships =>
      'علاقات الشرح المرسوم غير صالحة.';

  @override
  String get artworkPreparationLostVisibleDetailsOriginalProjectKept =>
      'تجهيز الرسم فقد تفاصيل ظاهرة. تم الحفاظ على المشروع الأصلي.';

  @override
  String get invalidArtworkComparison => 'مقارنة الرسومات غير صالحة.';

  @override
  String
  get generatedArtworkCannotAnimatedAsIndependentCompleteElementsOriginalProjectKept =>
      'الرسم المولّد لا يسمح بتحريك عناصر كاملة ومستقلة بأمان. تم الحفاظ على المشروع الأصلي.';

  @override
  String get couldNotCompleteArtworkIntegrityReviewOriginalProjectKept =>
      'تعذر إكمال فحص سلامة الرسومات. تم الحفاظ على المشروع الأصلي.';

  @override
  String get refiningCompleteSceneElementsWithoutRedrawing =>
      'تحسين فصل عناصر المشهد الكاملة دون إعادة الرسم…';

  @override
  String get reusingReviewedScenePreparation =>
      'جارٍ إعادة استخدام تجهيز المشاهد المتحقق منه…';

  @override
  String get savingReviewedScenePreparation =>
      'جارٍ حفظ تجهيز المشاهد المتحقق منه…';

  @override
  String
  get separatedArtworkLostVisibleDetailsApprovedBoardKeptIntactPenDrawingParts =>
      'فصل الرسم فقد تفاصيل ظاهرة. احتُفظ باللوحة المعتمدة سليمة للرسم بالقلم؛ ولن تتحرك أجزاؤها منفردة.';

  @override
  String
  get chooseNarrationScenesTimelineOrderRegularCreationKeepsExistingTimingDirectAudio =>
      'اختر مشاهد التعليق بترتيب التايملاين. الإنشاء المعتاد يحافظ على التوقيت الموجود. الإخراج التلقائي يحفظ نسخة أصلية ويستبدل النطاق من أول لآخر تسجيل مختار، بما فيه الرسومات والكاميرات التي بلا صوت بينهما. تُحفظ المشاهد خارج النطاق.';

  @override
  String
  get projectAudioSelectedDirectAudioBacksUpOriginalRebuildsRangeBetweenChosen =>
      'تم اختيار أصوات المشروع. الإخراج التلقائي يحفظ نسخة أصلية ويعيد بناء النطاق بين التسجيلات المختارة، ويستبدل الرسومات والكاميرات التي بلا صوت داخله. الإنشاء المعتاد يحافظ على توقيت المشاهد.';

  @override
  String get directAudio => 'إخراج تلقائي من الصوت';

  @override
  String
  get automaticDirectionCouldNotRouteEveryRequiredArrowSafelyBetweenSceneElements =>
      'تعذر توصيل كل الأسهم المطلوبة بمسارات آمنة بين عناصر المشهد دون تداخل مع الرسومات أو الأسهم الأخرى. تم الحفاظ على المشروع الأصلي والتعديلات اليدوية.';

  @override
  String get connectorHasNoSafeRouteAroundArtworkChangeNotApplied =>
      'لا يوجد مسار آمن للسهم حول الرسومات. لم يُطبَّق التغيير.';

  @override
  String
  get automaticDirectionStoppedBeforeRebuildingProjectOriginalProjectKept =>
      'توقف الإخراج التلقائي قبل إعادة بناء المشروع. تم الحفاظ على المشروع الأصلي.';

  @override
  String get keepAutomaticVisualDirectionWithin2000Characters =>
      'اكتب توجيه الرسم للإخراج التلقائي في حدود ٢٠٠٠ حرف.';

  @override
  String
  get automaticallyDirectSelectedAudioBackUpOriginalRebuildSceneTimingConnectedReference =>
      'أخرج الصوت المختار تلقائيًا: احفظ نسخة أصلية، وأعد بناء توقيت المشاهد ولوحات مترابطة بأسلوب المرجع، مع الحفاظ على الصوت الأصلي ومراجعة النتيجة.';

  @override
  String
  get rebuildChosenNarrationScenesTheirTimingAfterSavingOriginalBackupKeepSource =>
      'أعد بناء مشاهد التعليق المختارة وتوقيتها بعد حفظ نسخة أصلية. احتفظ بالصوت وأزل فراغات التوزيع القديمة. الرسومات المقفلة أو المخفية تظل محمية.';

  @override
  String
  get automaticDirectionNeedsAudioStyleReferenceOriginalProjectBackupSupport =>
      'الإخراج التلقائي يحتاج صوتًا ومرجع ستايل وإمكانية حفظ نسخة أصلية من المشروع.';

  @override
  String get attachNarrationBeforeAutomaticDirection =>
      'أرفق التعليق الصوتي قبل الإخراج التلقائي.';

  @override
  String
  get automaticDirectionCannotReplaceUnselectedAudioSelectNarrationScenesRangeChooseSmaller =>
      'لا يمكن للإخراج التلقائي استبدال صوت غير مختار. اختر مشاهد التعليق داخل هذا النطاق أو اختر نطاقًا أصغر.';

  @override
  String get savingOriginalProjectBeforeAutomaticDirection =>
      'جارٍ حفظ نسخة أصلية قبل الإخراج التلقائي…';

  @override
  String get planningConnectedScenesRecording =>
      'جارٍ تخطيط مشاهد مترابطة من التسجيل…';

  @override
  String get invalidAutomaticDirectionPlan => 'خطة الإخراج التلقائي غير صالحة.';

  @override
  String get invalidTranscriptCorrection => 'تصحيح التفريغ غير صالح.';

  @override
  String
  get newVideosUseVisualReferenceStudioComposeCompleteScenesSeparateElementsSynchronize =>
      'الفيديوهات الجديدة تستخدم استوديو المرجع البصري لتكوين مشاهد كاملة وفصل عناصرها ومزامنة الصوت المرفق. الكتابة داخل الرسومات المُولّدة جزء من الرسم. تعديل العناصر الموجودة يحافظ على النصوص الأصلية القابلة للتحرير.';

  @override
  String get planningVisualScenesNarration =>
      'جارٍ تقسيم المحتوى إلى مشاهد بصرية…';

  @override
  String get generatingCompleteVisualScenes =>
      'جارٍ رسم المشاهد البصرية كاملة…';

  @override
  String get separatingVisualSceneElements => 'جارٍ فصل عناصر المشاهد البصرية…';

  @override
  String get preparingVisualSceneElements =>
      'جارٍ تجهيز عناصر المشاهد البصرية…';

  @override
  String get visualSceneProductionUnavailableNoArtworkChanged =>
      'إنتاج المشاهد البصرية غير متاح. لم تتغير الرسومات.';

  @override
  String get visualScenePreparationNeedsReview =>
      'تجهيز المشاهد البصرية يحتاج إلى مراجعة.';

  @override
  String
  get referenceTextureAppliedIndividualIllustrationsTextStaysEditableImagesRetainElementEntrance =>
      'خامة المرجع تُطبّق على كل رسمة منفصلة، والنصوص تظل قابلة للتحرير. الصور تستخدم إعدادات ظهور العنصر؛ اطلب رسومات متجهة لو تفضّل حركة القلم.';

  @override
  String get generatingReferenceStyleArtworkMayTakeSeveralMinutesYouCanStop =>
      'جارٍ توليد رسومات بخامة مرجع الستايل. قد يستغرق عدة دقائق؛ يمكنك الإيقاف.';

  @override
  String
  get automaticVisualReviewStoppedAtLimitCompletedEditsRemainUndoableReviewPreview =>
      'توقفت المراجعة البصرية التلقائية عند حدّها. التعديلات المكتملة قابلة للتراجع. راجع المعاينة وحدد المشكلة المتبقية في طلب جديد.';

  @override
  String
  get directorResponseTimedOutCompletedEditsRemainUndoableRetrySpecificRequestDo =>
      'انتهت مهلة رد مخرج الفيديو. التعديلات المكتملة قابلة للتراجع. أعد المحاولة بطلب محدد دون إعادة إنشاء المشاهد المكتملة.';

  @override
  String get reviewingDrawingAgainstEveryDesignReference =>
      'جارٍ مراجعة الرسم مقابل كل مراجع التصميم…';

  @override
  String get correctingDrawingAutomaticallyUsingVisualReview =>
      'جارٍ تصحيح الرسم تلقائيًا بناءً على المراجعة البصرية…';

  @override
  String get replanningDrawingAutomaticallyResolveRepeatedVisualDifferences =>
      'جارٍ إعادة تخطيط الرسم تلقائيًا لمعالجة الاختلافات البصرية المتكررة…';

  @override
  String
  get automaticCorrectionReplanningCouldNotResolveRemainingVisualDifferencesSavedArtworkUnchanged =>
      'لم يتمكن التصحيح وإعادة التخطيط التلقائي من معالجة الاختلافات البصرية المتبقية. لم تتغير الرسومات المحفوظة.';

  @override
  String get generationStoppedSavedArtworkUnchanged =>
      'تم إيقاف التوليد. لم تتغير الرسومات المحفوظة.';

  @override
  String
  get imageStillDiffersDesignReferencesAfterVisualReviewSavedArtworkUnchangedRefine =>
      'ما زالت الصورة مختلفة عن مراجع التصميم بعد المراجعة البصرية. لم تتغير الرسومات المحفوظة. وضّح البروفايل أو وصف المشهد وأعد المحاولة.';

  @override
  String
  get visualReviewDesignReferencesUnavailableSavedArtworkUnchangedUseConnectionSupportsMultiple =>
      'المراجعة البصرية لمراجع التصميم غير متاحة. لم تتغير الرسومات المحفوظة. استخدم اتصالًا يدعم صورًا متعددة.';

  @override
  String
  get referenceStyleImageGenerationUnavailableNoArtworkChangedChooseVectorArtworkExplicitly =>
      'توليد صور بخامة المرجع غير متاح. لم تُغيّر الرسومات. اختر الرسومات المتجهة صراحةً أو أعد المحاولة عندما يتاح توليد الصور.';

  @override
  String
  get artworkGenerationTimedOutNoCandidateArtworkCommittedRetryStopRequest =>
      'انتهت مهلة توليد الرسم. لم يُعتمد أي رسم مرشح. أعد المحاولة أو أوقف الطلب.';

  @override
  String get attachImage => 'إرفاق صورة';

  @override
  String get editScope => 'نطاق التعديل';

  @override
  String get elementsNamedShownRequest => 'العناصر المذكورة أو الظاهرة في طلبك';

  @override
  String get selectedElementsOnly => 'العناصر المحددة فقط';

  @override
  String get currentScene => 'المشهد الحالي';

  @override
  String get targetScreenshot => 'صورة العناصر المطلوبة';

  @override
  String get styleReference => 'مرجع الستايل';

  @override
  String get attachTargetScreenshot => 'إرفاق صورة العناصر';

  @override
  String get attachStyleReference => 'إرفاق مرجع الستايل';

  @override
  String get preparingReferenceImage => 'جارٍ تجهيز الصورة المرجعية…';

  @override
  String get revisingRequestedArtwork => 'جارٍ تعديل الرسومات المطلوبة…';

  @override
  String get couldNotAttachImageUsePngJpegUp10MbVisualModel =>
      'تعذر إرفاق الصورة. استخدم PNG أو JPEG حتى 10 ميجابايت مع نموذج يدعم الصور.';

  @override
  String get projectCanvasChangedReopenVideoDirector =>
      'تغيّر المشروع أو مقاس اللوحة. افتح مخرج الفيديو من جديد.';

  @override
  String get downloadSpeechModel574Mb =>
      'تنزيل نموذج تفريغ الصوت (574 ميجابايت)';

  @override
  String get downloadingSpeechModel => 'جارٍ تنزيل نموذج تفريغ الصوت…';

  @override
  String get reconnect => 'إعادة الاتصال';

  @override
  String get send => 'إرسال';

  @override
  String get stopping => 'جارٍ الإيقاف…';

  @override
  String get videoPreview => 'معاينة الفيديو';

  @override
  String get discuss => 'مناقشة';

  @override
  String get createEdit => 'إنشاء وتعديل';

  @override
  String get revisingSelectedDrawing => 'جارٍ تعديل الرسم المحدد…';

  @override
  String get videoDirector => 'مخرج الفيديو';

  @override
  String get thinkingAboutVideo => 'جارٍ التفكير في الفيديو…';

  @override
  String get planningCompleteScenes => 'جارٍ تخطيط المشاهد كاملة…';

  @override
  String get generatingSceneDrawings => 'جارٍ تجهيز رسومات المشاهد…';

  @override
  String get synchronizingDrawingsRecording =>
      'جارٍ مزامنة الرسومات مع التسجيل…';

  @override
  String get applyingSceneEdits => 'جارٍ تطبيق تعديلات المشهد…';

  @override
  String get renderingReviewFrame => 'جارٍ رسم فريم للمراجعة…';

  @override
  String get savingProject => 'جارٍ حفظ المشروع…';

  @override
  String get chooseExportSettingsDestination =>
      'اختر إعدادات التصدير ومكان الحفظ';

  @override
  String get reviewingResult => 'جارٍ مراجعة النتيجة…';

  @override
  String get couldNotRestoreDirectorConversation =>
      'تعذّر استعادة محادثة مخرج الفيديو.';

  @override
  String get enterRequestScriptWithinAllowedLength =>
      'اكتب طلبًا أو اسكريبت ضمن الحد المسموح.';

  @override
  String get directorReachedStepLimitReviewProjectContinueConversation =>
      'وصل المساعد لحد خطوات الطلب. راجع المشروع وأكمل المحادثة.';

  @override
  String get projectChangedSendRequestAgainUseCurrentProject =>
      'تغيّر المشروع. أرسل طلبك مجددًا للعمل على حالته الحالية.';

  @override
  String get directorReturnedInvalidOperationCompletedEditsRemainUndoable =>
      'اقترح المساعد عملية غير صالحة. التعديلات المكتملة تظل قابلة للتراجع.';

  @override
  String get couldNotCompleteDirectorRequestCompletedEditsRemainUndoable =>
      'تعذّر إكمال الطلب. التعديلات المكتملة تظل قابلة للتراجع.';

  @override
  String get transcribingRecording => 'جارٍ تفريغ التسجيل…';

  @override
  String get couldNotAnalyzeRecordingCheckSpeechModelAudioFile =>
      'تعذّر تحليل التسجيل. تحقق من نموذج التفريغ وملف الصوت.';

  @override
  String
  get describeVideoPasteScriptAttachRecordingDiscussDirectionAskDirectorCreateIt =>
      'صف الفيديو أو أضف الاسكريبت أو التسجيل. ناقش الاتجاه واطلب من المساعد إنشاءه. يمكنك التراجع عن التعديلات من المحرر.';

  @override
  String get you => 'أنت';

  @override
  String get reviewTranscriptBeforeCreatingScenes =>
      'راجع النص المفرّغ قبل إنشاء المشاهد.';

  @override
  String get removeRecording => 'إزالة التسجيل';

  @override
  String get messageVideoScript => 'رسالة أو اسكريبت الفيديو';

  @override
  String get attachRecording => 'إرفاق تسجيل';

  @override
  String get useProjectAudio => 'استخدام أصوات المشروع';

  @override
  String get projectNarration => 'التعليق الصوتي للمشروع';

  @override
  String get readingProjectNarration => 'جارٍ قراءة أصوات المشروع…';

  @override
  String get transcribingProjectNarration =>
      'جارٍ تفريغ أصوات المشروع بالترتيب…';

  @override
  String
  get chooseNarrationScenesTimelineOrderCreatingVideoReplacesTheirDrawingsOneUndo =>
      'اختر مشاهد التعليق الصوتي حسب ترتيب التايملاين. إنشاء الفيديو يستبدل رسوماتها بخطوة تراجع واحدة، مع الحفاظ على الصوت والكاميرا وتوقيت المشاهد. المشاهد غير المختارة لا تتغير.';

  @override
  String get noAudibleNarrationFoundProjectAddAudioSceneFirst =>
      'لا يوجد تعليق صوتي مسموع داخل المشروع. أضف صوتًا لأحد المشاهد أولًا.';

  @override
  String get useSelectedAudio => 'استخدام الأصوات المختارة';

  @override
  String
  get projectAudioSelectedCreatingReplacesDrawingsChosenScenesAudioTimelineStayUnchanged =>
      'تم اختيار أصوات المشروع. الإنشاء يستبدل رسومات المشاهد المختارة مع الحفاظ على الصوت والتايملاين.';

  @override
  String get projectAudioChangedChooseProjectAudioAgain =>
      'تغيّر المشروع أو الصوت. اختر أصوات المشروع من جديد.';

  @override
  String get couldNotAnalyzeProjectNarrationCheckSelectedClipsSpeechModel =>
      'تعذّر تحليل أصوات المشروع. تحقق من المقاطع المختارة ونموذج التفريغ.';

  @override
  String get chooseAtLeastOneNarrationScene =>
      'اختر مشهد تعليق صوتي واحدًا على الأقل.';

  @override
  String get projectNarrationNeedsValidTranscript =>
      'التعليق الصوتي للمشروع يحتاج إلى تفريغ صالح.';

  @override
  String
  get selectedScenesContainLockedHiddenDrawingsUnlockShowThemBeforeReplacingDrawings =>
      'المشاهد المختارة تحتوي رسومات مقفلة أو مخفية. افتح قفلها أو أظهرها قبل استبدال الرسومات.';

  @override
  String get generatedDrawingsWouldChangeProjectTimingNoScenesWereChanged =>
      'الرسومات المولّدة ستغيّر توقيت المشروع. لم يتغير أي مشهد.';

  @override
  String
  get projectNarrationNeedsOneCompleteBoardPerSelectedSceneNoScenesWere =>
      'التعليق الصوتي يحتاج لوحة كاملة واحدة لكل مشهد مختار. لم يتغير أي مشهد.';

  @override
  String
  get attachStyleReferenceBeforeGeneratingProjectScenesReferenceImageMode =>
      'أرفق مرجع ستايل قبل توليد مشاهد المشروع بوضع الصور المرجعية.';

  @override
  String get penTipX => 'سن القلم أفقيًا (%)';

  @override
  String get penTipY => 'سن القلم رأسيًا (%)';

  @override
  String get enterPercentage0100 => 'أدخل نسبة من صفر إلى 100.';

  @override
  String get adjustImportedHand => 'ضبط اليد المستوردة';

  @override
  String get clickPenTipImageAlignItDrawing =>
      'اضغط على سن القلم في الصورة لمحاذاته مع الرسم.';

  @override
  String get penTipAlignment => 'محاذاة سن القلم';

  @override
  String get importedHandSize => 'حجم اليد المستوردة';

  @override
  String get resetHandAlignment => 'استعادة محاذاة اليد';

  @override
  String get drawingHand => 'الرسم واليد';

  @override
  String get importCustomHandPng => 'إضافة يد مخصصة بصيغة PNG';

  @override
  String get couldNotImportDrawingHandChooseValidPngImage =>
      'تعذّرت إضافة اليد. اختر صورة PNG صالحة.';

  @override
  String get drawingSettingsChangedReopenDialog =>
      'تغيّرت إعدادات الرسم. افتح هذه النافذة من جديد.';

  @override
  String get videoToolsMissingBuildUseCompleteMacOsApplication =>
      'أدوات الفيديو غير موجودة في هذا البناء. استخدم نسخة macOS الكاملة من التطبيق.';

  @override
  String get savePortableCopy => 'حفظ نسخة محمولة';

  @override
  String get openVideoDocumentPortableFolder =>
      'فتح مشروع فيديو أو مجلد نسخة محمولة';

  @override
  String get videoPackage => 'مشروع فيديو';

  @override
  String
  get copiesVideoDrawingsAudioIntoOneMovableFolderOriginalSaveLocationStays =>
      'ينسخ الفيديو والرسومات والصوت في مجلد واحد يمكن نقله. يظل مكان حفظ المشروع الأصلي كما هو.';

  @override
  String get folderName => 'اسم المجلد';

  @override
  String get useShortFolderNameWithoutSlashesReservedCharacters =>
      'استخدم اسم مجلد قصيرًا دون شرطات مسار أو رموز محجوزة.';

  @override
  String get cancellingCopy => 'جارٍ إلغاء النسخ…';

  @override
  String get copyCouldNotSavedChooseAnotherFolderNameExistingFilesUnchanged =>
      'تعذّر حفظ النسخة. اختر مجلدًا أو اسمًا آخر؛ الملفات الموجودة لم تتغيّر.';

  @override
  String get copyCancelled => 'أُلغي النسخ.';

  @override
  String get portableCopySavedOpenFolderResumeOnAnotherLocation =>
      'حُفظت النسخة المحمولة. افتح مجلدها لمتابعة العمل بعد نقلها.';

  @override
  String get chooseFolderSaveCopy => 'اختيار مكان وحفظ النسخة';

  @override
  String get addLibraryAnnotation => 'إضافة علامة من المكتبة';

  @override
  String get addAnnotation => 'إضافة العلامة';

  @override
  String get chooseAnotherGraphic => 'اختيار رسم آخر';

  @override
  String get drawBoxWhereAnnotationShouldAppearProportionsPreserved =>
      'ارسم مربعًا في مكان ظهور العلامة. ستُحفظ نسب أبعادها دون تشويه.';

  @override
  String get videoChangedReopenLibraryInsertion =>
      'تغيّر الفيديو. افتح إضافة العلامة من المكتبة من جديد.';

  @override
  String get libraryArtworkCouldNotPrepared =>
      'تعذّر تجهيز رسم المكتبة. حاول مرة أخرى.';

  @override
  String get videoAudio => 'صوت الفيديو';

  @override
  String get drawingSoundClipsCannotOverlap =>
      'مقاطع صوت الرسم لا يمكن أن تتداخل مع بعضها.';

  @override
  String get playOnlyWhilePenDraws => 'تشغيل أثناء حركة القلم فقط';

  @override
  String get silencesClipAfterDrawingCompletesWhenTrackingLost =>
      'يسكت هذا المقطع بعد اكتمال الرسم أو عند فقد هدف التتبّع.';

  @override
  String get originalVideoAudio => 'الصوت الأصلي للفيديو';

  @override
  String get videoHasNoOriginalAudio => 'هذا الفيديو لا يحتوي على صوت أصلي.';

  @override
  String get addAudio => 'إضافة صوت';

  @override
  String get audioPositionSeconds => 'بداية المقطع في الفيديو (ثانية)';

  @override
  String get audioPositionMustWithinVideo =>
      'حدّد بداية المقطع داخل مدة الفيديو.';

  @override
  String get audioExtendsBeyondSourceVideo =>
      'الصوت يتجاوز نهاية الفيديو. قصّ المقطع أو عدّل بدايته قبل التطبيق.';

  @override
  String get videoAudioChangedReopenAudioEditing =>
      'تغيّر الفيديو أو الصوت. افتح تعديل الصوت من جديد.';

  @override
  String get correctTargetOnFrame => 'تصحيح الهدف على هذا الفريم';

  @override
  String get drawBoxAroundSameTargetOnPausedFrameOnlyFrameCorrectedReanalyse =>
      'ارسم مربعًا حول نفس الهدف على الفريم المتوقف. يُصحّح هذا الفريم فقط؛ أعد التحليل من هنا لتحديث الجزء التالي.';

  @override
  String get videoAnnotation => 'الشرح على فيديو';

  @override
  String get importVideoPauseOnTargetThenDrawReviewTracking =>
      'استورد فيديو، وتوقّف عند الهدف، ثم ارسم وراجع التتبّع.';

  @override
  String get chooseVideoFile => 'اختر ملف فيديو.';

  @override
  String get checkingVideoFramesSourceIdentity =>
      'فحص فريمات الفيديو وبصمة المصدر…';

  @override
  String get closeWorkspaceRetryImportingVideo =>
      'أغلق مساحة الفيديو ثم حاول الاستيراد مجددًا.';

  @override
  String get importVideo => 'استيراد فيديو';

  @override
  String get endS => 'النهاية (ث)';

  @override
  String get onlyIntervalAnalysedManualCorrectionsOtherIntervalsPreserved =>
      'يُحلّل هذا الجزء فقط، مع الحفاظ على التصحيحات اليدوية وبقية المسار.';

  @override
  String validTrackingFrames(Object valid, Object total) {
    return 'فريمات التتبّع الصالحة: $valid / $total';
  }

  @override
  String get trackingCouldNotPreparedCheckSelectedIntervalRetry =>
      'تعذّر تجهيز التتبّع. راجع الفترة المحددة وحاول مجددًا.';

  @override
  String get targetVideoChangedReopenTrackingReview =>
      'تغيّر الهدف أو الفيديو. افتح مراجعة التتبّع من جديد.';

  @override
  String get analyseInterval => 'تحليل الجزء المحدد';

  @override
  String get selectTrackingTarget => 'تحديد هدف التتبّع';

  @override
  String get drawBoxAroundTargetSetContentAreaExcludeFixedToolbars =>
      'ارسم مربعًا حول الهدف. حدّد منطقة المحتوى لاستبعاد أشرطة الأدوات الثابتة.';

  @override
  String get trackingTarget => 'هدف التتبّع';

  @override
  String get contentArea => 'منطقة المحتوى';

  @override
  String get pauseOnSelectedFrameContinue =>
      'توقّف على الفريم المحدد للمتابعة.';

  @override
  String get selectLargerTargetArea => 'حدّد منطقة أكبر للهدف.';

  @override
  String get contentAreaMustContainTarget =>
      'يجب أن تشمل منطقة المحتوى الهدف بالكامل.';

  @override
  String get reviewTracking => 'مراجعة التتبّع';

  @override
  String get reviewSavedTracking => 'مراجعة هدف تتبّع محفوظ';

  @override
  String get annotationTiming => 'توقيت العلامة';

  @override
  String get annotationProperties => 'خصائص العلامة';

  @override
  String get annotationPositionSize => 'موقع العلامة وحجمها';

  @override
  String get deleteAnnotation => 'حذف العلامة';

  @override
  String get enterPositiveSize => 'أدخل حجمًا أكبر من صفر.';

  @override
  String get positionMeasuredSourceVideoPixels =>
      'الموقع بوحدات بكسل الفيديو الأصلي.';

  @override
  String get positionMeasuredTrackingTargetAnchorItFollowsSavedTrackingPath =>
      'الموقع بالنسبة إلى نقطة تثبيت الهدف، ويتحرك مع مسار التتبّع المحفوظ.';

  @override
  String get drawingDurationS => 'مدة رسم العلامة (ث)';

  @override
  String get enterNonNegativeDuration => 'أدخل مدة صحيحة لا تقل عن صفر.';

  @override
  String get enterPositiveDrawingDuration => 'أدخل مدة رسم صحيحة أكبر من صفر.';

  @override
  String get annotationVideoChangedReopenProperties =>
      'تغيّرت العلامة أو الفيديو. افتح خصائصها من جديد.';

  @override
  String get timingChangesAppliedTogetherCancelKeepsDocumentUnchanged =>
      'تُطبّق تغييرات التوقيت معًا. الإلغاء يحافظ على المستند دون تعديل.';

  @override
  String get videoCouldNotPrepared => 'تعذّر تجهيز الفيديو.';

  @override
  String get pauseVideoSuccessfullyBeforeEditingAudio =>
      'أوقف الفيديو بنجاح قبل تعديل الصوت.';

  @override
  String get pauseVideoSuccessfullyBeforeExporting =>
      'أوقف الفيديو بنجاح قبل التصدير.';

  @override
  String get exportMp4 => 'تصدير MP4';

  @override
  String get cancellingExport => 'إلغاء التصدير…';

  @override
  String get videoSaved => 'تم حفظ الفيديو.';

  @override
  String get exportCancelled => 'تم إلغاء التصدير.';

  @override
  String get videoExportCouldNotCompleted => 'تعذّر إكمال تصدير الفيديو.';

  @override
  String get videoSavedButTemporaryResourcesCouldNotReleased =>
      'تم حفظ الفيديو، لكن تعذّر تنظيف الموارد المؤقتة.';

  @override
  String get reviewAnnotationTimingConflictsBeforeExporting =>
      'راجع تعارضات توقيت العلامات قبل التصدير.';

  @override
  String get previousVideoFrame => 'فريم الفيديو السابق';

  @override
  String get nextVideoFrame => 'فريم الفيديو التالي';

  @override
  String get videoPosition => 'موضع الفيديو';

  @override
  String get afterDrawing => 'بعد اكتمال الرسم';

  @override
  String exitSS(Object start, Object end) {
    return 'الاختفاء من $start ث إلى $end ث';
  }

  @override
  String get elementBehavior => 'سلوك العنصر';

  @override
  String get keepVisible => 'يبقى ظاهرًا';

  @override
  String get disappearAfterDrawing => 'اختفاء بعد الرسم';

  @override
  String get keepVisibleAfterDrawingS =>
      'يبقى ظاهرًا بعد اكتمال الرسم لمدة (ث)';

  @override
  String get exitAnimation => 'حركة الاختفاء';

  @override
  String get fadeOut => 'تلاشي';

  @override
  String get shrinkOut => 'انكماش خفيف';

  @override
  String get slideOut => 'انزلاق';

  @override
  String get exitDirection => 'اتجاه الاختفاء';

  @override
  String get left => 'يسار';

  @override
  String get right => 'يمين';

  @override
  String get up => 'أعلى';

  @override
  String get down => 'أسفل';

  @override
  String get exitDurationS => 'مدة حركة الاختفاء (ث)';

  @override
  String
  get exitStartsAfterDrawingCompletesChosenHoldSceneAudioTimingStayUnchanged =>
      'يبدأ الاختفاء بعد اكتمال الرسم ومدة البقاء المحددة. لا يغيّر توقيت المشهد أو الصوت.';

  @override
  String get holdMust03600SecondsExitDurationMust010Seconds =>
      'مدة البقاء من ٠ إلى ٣٦٠٠ ثانية، ومدة الاختفاء من ٠ إلى ١٠ ثوانٍ.';

  @override
  String get preparingPreview => 'تجهيز المعاينة…';

  @override
  String get previewExit => 'معاينة الاختفاء';

  @override
  String get previewCouldNotPreparedRetryReopenDraft =>
      'تعذّر تجهيز المعاينة. أعد المحاولة أو افتح الإعدادات من جديد.';

  @override
  String get sceneChangedReopenDraftBeforeApplying =>
      'تغيّر المشهد. افتح الإعدادات من جديد قبل التطبيق.';

  @override
  String previewTimeS(Object time) {
    return 'وقت المعاينة $time ث';
  }

  @override
  String get exitExceedsSceneEndIncreaseSceneHoldShortenBehaviorSeeFullExit =>
      'الاختفاء يتجاوز نهاية المشهد. زِد مدة بقاء المشهد أو قلّل مدة هذا السلوك لمشاهدة الاختفاء كاملًا.';

  @override
  String get appliesSelectedUnlockedElementsCancelLeavesProjectUnchanged =>
      'يطبّق على العناصر المحددة غير المقفلة. الإلغاء لا يغيّر المشروع.';

  @override
  String drawSWaitS(Object duration, Object delay) {
    return 'رسم $duration ث · تأخير $delay ث';
  }

  @override
  String get enlargeElement => 'تكبير العنصر';

  @override
  String get showOnBoard => 'إظهار على اللوحة';

  @override
  String get selectElementInspect => 'حدد عنصرًا لعرض خصائصه';

  @override
  String get batchEdit => 'تعديل جماعي';

  @override
  String get elementProperties => 'خصائص العنصر';

  @override
  String get inspectOneElement => 'فحص عنصر من التحديد';

  @override
  String get entireSelection => 'التحديد بالكامل';

  @override
  String get timing => 'التوقيت';

  @override
  String get position => 'الموضع';

  @override
  String get previewElementDrawing => 'معاينة رسم العنصر';

  @override
  String get artworkKeepsOriginalAppearance => 'هذا الرسم يحتفظ بمظهره الأصلي';

  @override
  String startsAt(Object time) {
    return 'يبدأ عند $time';
  }

  @override
  String get mixedValues => 'قيم مختلفة';

  @override
  String get inspectOneElementEditAppearance =>
      'اختر عنصرًا من التحديد لتعديل مظهره';

  @override
  String get addOffset => 'زيادة أو تقليل القيمة';

  @override
  String get setValue => 'تعيين قيمة موحّدة';

  @override
  String get adjustment => 'مقدار التغيير';

  @override
  String get enterFiniteNumber => 'أدخل رقمًا صالحًا';

  @override
  String get enterValidDrawingPosition => 'أدخل رقمًا صحيحًا ضمن ترتيب العناصر';

  @override
  String get moreLayerActions => 'إجراءات أخرى للطبقات';

  @override
  String get applySelection => 'تطبيق على التحديد';

  @override
  String get onlySelectedElementsChange =>
      'التغييرات تطبّق على العناصر المحددة فقط';

  @override
  String get chooseDestination => 'اختر مكان النقل';

  @override
  String moveElements(Object count) {
    return 'نقل $count عناصر';
  }

  @override
  String get chooseDestinationInternalOrderPreserved =>
      'اختر موضعًا جديدًا مع الحفاظ على ترتيبها الداخلي';

  @override
  String get relativeElement => 'بالنسبة لعنصر';

  @override
  String get positionOrder => 'موضع في الترتيب';

  @override
  String get referenceElement => 'العنصر المرجعي';

  @override
  String get searchByNameThumbnail => 'ابحث بالاسم أو الصورة…';

  @override
  String get newPosition => 'الموضع الجديد';

  @override
  String get drawBeforeElement => 'يرسم قبل العنصر';

  @override
  String get drawAfterElement => 'يرسم بعد العنصر';

  @override
  String get drawingPosition => 'الموضع في ترتيب الرسم';

  @override
  String get drawFirst => 'يرسم أولًا';

  @override
  String get drawLast => 'يرسم أخيرًا';

  @override
  String get drawingOrderPreview => 'معاينة ترتيب الرسم';

  @override
  String get reorderingChangesDrawingTimingOverlap =>
      'تغيير الترتيب يغيّر توقيت الرسم والتراكب';

  @override
  String get applyMove => 'تطبيق النقل';

  @override
  String get filterLayers => 'تصفية الطبقات';

  @override
  String get allLayers => 'كل الطبقات';

  @override
  String get selectedLayersOnly => 'الطبقات المحددة فقط';

  @override
  String get searchElements => 'ابحث عن عنصر…';

  @override
  String get topLayersDrawLast => 'الأعلى يُرسم أخيرًا';

  @override
  String get clearFiltersDragLayers => 'ألغِ التصفية لسحب الطبقات';

  @override
  String get moveSelection => 'نقل التحديد';

  @override
  String get videoFormat => 'تنسيق الفيديو';

  @override
  String get size => 'المقاس';

  @override
  String get editingAudio => 'المونتاج والصوت';

  @override
  String get setUpVideoBoardAppearanceBeforeExport =>
      'اضبط الفيديو ومظهر اللوحة قبل التصدير';

  @override
  String get videoBoard => 'الفيديو واللوحة';

  @override
  String get drawingPen => 'الرسم والقلم';

  @override
  String get watermark => 'العلامة المائية';

  @override
  String get projectName => 'اسم المشروع';

  @override
  String get boardPreview => 'معاينة اللوحة';

  @override
  String get boardBackground => 'خلفية اللوحة';

  @override
  String get changesAppearHereBeforeApplying =>
      'تظهر التغييرات هنا قبل تطبيقها';

  @override
  String get resolution => 'الدقة';

  @override
  String get frames => 'الإطارات';

  @override
  String get background => 'الخلفية';

  @override
  String get saveChanges => 'حفظ التغييرات';

  @override
  String get restoreDefaults => 'استعادة الافتراضي';

  @override
  String get landscape => 'أفقي';

  @override
  String get portrait => 'عمودي';

  @override
  String get customSize => 'مقاس مخصص';

  @override
  String get viewAll => 'عرض الكل';

  @override
  String get paper => 'ورقية';

  @override
  String get frameRate => 'معدل الإطارات';

  @override
  String get resolutionChangesKeepDrawingCoordinates =>
      'تغيير المقاس يحافظ على إحداثيات الرسم';

  @override
  String get projectSettingsChangedReopenDialogReviewLatestValues =>
      'تغيّرت إعدادات المشروع. أعد فتح النافذة لمراجعة القيم الحالية.';

  @override
  String get evenDimensions648192Max335Mp =>
      'أبعاد زوجية: 64–8192؛ أقصى مساحة 33.5 ميجابكسل';

  @override
  String get useHhMmSsFfWithinSelectedRate =>
      'استخدم HH:MM:SS:FF ضمن معدل الإطارات المختار';

  @override
  String get chooseProRes44444444XqTransparency =>
      'اختار ProRes 4444 أو 4444 XQ للشفافية.';

  @override
  String get movCodec => 'ترميز MOV';

  @override
  String get audioChannels => 'قنوات الصوت';

  @override
  String get audioSampleRate => 'معدل عينات الصوت';

  @override
  String get mono => 'أحادي';

  @override
  String get stereo => 'ستيريو';

  @override
  String get startingTimecodeNdfMov => 'تايم كود MOV الابتدائي · NDF';

  @override
  String get movRec709SdrMp4H264ProResDoesNotAdd =>
      'MOV: Rec.709 SDR · MP4: H.264. اختيار ProRes لا يضيف HDR أو عمق ألوان للمصدر.';

  @override
  String
  get progressiveSquarePixelsInterlacedAnamorphicHdr360StereoscopicProjectsNotSupported =>
      'فيديو تدريجي وبكسلات مربعة. المتداخل والأنامورفيك وHDR و360° والمجسّم غير مدعومة.';

  @override
  String get keepNarrationAtConsistentListeningLevelAcrossScenes =>
      'وحّد مستوى سماع التعليق الصوتي بين المشاهد.';

  @override
  String get chooseRecordings => 'اختر التسجيلات';

  @override
  String selected(Object count, Object total) {
    return 'المحدد: $count من $total';
  }

  @override
  String get chooseListeningLevel => 'اختر مستوى الصوت';

  @override
  String get useTargetLevelMatchRecordingAlreadySoundsRight =>
      'اختر مستوى مستهدفًا، أو طابق تسجيلًا مستواه مناسب لك.';

  @override
  String get matchNarration => 'مطابقة التعليق الصوتي مع';

  @override
  String get setTargetLevel => 'تحديد مستوى مستهدف';

  @override
  String
  get lufsMeasuresListeningLoudnessMoreNegativeValuesQuieter16StartingTarget =>
      'يقيس LUFS مستوى الصوت المسموع؛ القيم الأكثر سالبًا أهدأ. المستوى الافتراضي هو ‎-16.';

  @override
  String get referenceRecordingSetsLevelItOnlyChangedIfSelected =>
      'التسجيل المرجعي يحدد المستوى؛ لا يتغير إلا إذا حددته ضمن التسجيلات.';

  @override
  String get listenReview => 'استمع وراجع';

  @override
  String get afterMeasuringCompareOriginalPreparedAudioRecordingList =>
      'بعد القياس، قارن الصوت الأصلي والمجهز من قائمة التسجيلات.';

  @override
  String preparedChangesKeptUnchanged(Object changed, Object unchanged) {
    return 'مقاطع ستتغير: $changed · مقاطع ستبقى كما هي: $unchanged';
  }

  @override
  String get whatChangesWhatStays => 'ما الذي يتغير وما الذي يبقى؟';

  @override
  String get onlySelectedNarrationLeveledMusicPencilAudioTimingTrimsPreserved =>
      'تُسوّى التسجيلات المحددة فقط، وتبقى الموسيقى وصوت القلم والتوقيت والقص كما هي.';

  @override
  String get preparingAudioYouCanCancelWithoutChangingProject =>
      'جارٍ تجهيز الصوت. يمكنك الإلغاء دون تغيير المشروع.';

  @override
  String get selectAtLeastOneRecordingContinue =>
      'حدّد تسجيلًا واحدًا على الأقل للمتابعة.';

  @override
  String get measureSelectedRecordingsPreviewChanges =>
      'اضغط «قياس وتجهيز مستوى الصوت» لمعاينة التغييرات.';

  @override
  String get listenComparisonThenConfirmReviewApply =>
      'استمع للمقارنة، ثم فعّل «راجعت مستويات المقاطع المحددة بالصوت» لتطبيق التغييرات.';

  @override
  String get readyApplyYouCanUndoAllChangesOneStep =>
      'جاهز للتطبيق؛ يمكنك التراجع عن جميع التغييرات بخطوة واحدة.';

  @override
  String get noMeasurableLoudnessRecordingRetained =>
      'تعذر قياس ارتفاع الصوت؛ تم الاحتفاظ بالتسجيل كما هو.';

  @override
  String get matchAddedNarrationTargetLevelReferenceRecording =>
      'وحّد مستوى التعليق المضاف باستخدام مستوى محدد أو تسجيل مرجعي.';

  @override
  String get unifyNarrationLoudness => 'توحيد مستوى التعليق الصوتي';

  @override
  String
  get selectNarrationAcrossScenesChooseTargetReferenceThenReviewBeforeApplyingMusic =>
      'حدّد التعليقات الصوتية عبر المشاهد، واختر مستوى مستهدفًا أو مقطعًا مرجعيًا، ثم راجع قبل التطبيق. لا يتغير صوت الموسيقى أو القلم.';

  @override
  String get loudnessReference => 'المقطع المرجعي لمستوى الصوت';

  @override
  String get customTarget => 'مستوى مستهدف مخصص';

  @override
  String get targetLoudnessLufs => 'ارتفاع الصوت المستهدف (LUFS)';

  @override
  String get chooseTargetBetween3010Lufs => 'اختر مستوى بين ‎-30 و‎-10 LUFS.';

  @override
  String get selectAllNarrationClips => 'تحديد جميع مقاطع التعليق الصوتي';

  @override
  String get projectHasNoNarrationClips =>
      'لا يحتوي المشروع على مقاطع تعليق صوتي.';

  @override
  String get silentMutedRecordingRetained =>
      'تم الإبقاء على المقطع الصامت أو المكتوم كما هو.';

  @override
  String get targetNotReachedSafely =>
      'تعذر الوصول إلى المستوى المستهدف بأمان.';

  @override
  String get leveledAudioPrepared => 'تم تجهيز الصوت بالمستوى المطلوب.';

  @override
  String get alreadyAtTargetUnchanged =>
      'المقطع عند المستوى المطلوب بالفعل؛ لم يتغير.';

  @override
  String get listenBefore => 'استماع قبل التسوية';

  @override
  String get listenAfter => 'استماع بعد التسوية';

  @override
  String get measurePrepareLoudness => 'قياس وتجهيز مستوى الصوت';

  @override
  String
  get originalRecordingsPreservedLosslessPreparedAudioIncreasesProjectSizeClipsWithin0 =>
      'تُحفظ التسجيلات الأصلية. تزيد النسخة المعالجة دون فقد من حجم المشروع. لا تتغير المقاطع القريبة من الهدف بفارق لا يتجاوز ‎0.5 LU إذا كانت قممها آمنة.';

  @override
  String get iReviewedSelectedAudioLevels =>
      'راجعت مستويات المقاطع المحددة بالصوت.';

  @override
  String get projectChangedReopenLoudnessLeveling =>
      'تغير المشروع. افتح توحيد مستوى الصوت مجددًا.';

  @override
  String get invalidLoudnessDraft => 'مسودة توحيد مستوى الصوت غير صالحة.';

  @override
  String get unableProcessRecording => 'تعذرت معالجة التسجيل.';

  @override
  String get unableMeasureRecordingLoudness => 'تعذر قياس ارتفاع صوت التسجيل.';

  @override
  String get chooseAudibleReferenceBetween3010Lufs =>
      'اختر مقطعًا مرجعيًا مسموعًا بين ‎-30 و‎-10 LUFS.';

  @override
  String get selectedAudioExceedsLosslessLevelingLimit =>
      'تجاوز الصوت المحدد حد حجم المعالجة دون فقد.';

  @override
  String get recordingTooLargeLosslessLeveling =>
      'التسجيل أكبر من الحد المسموح للمعالجة دون فقد.';

  @override
  String get someRecordingsCouldNotReachTargetSafelyReviewDeselectThem =>
      'تعذر وصول بعض المقاطع إلى المستوى المستهدف بأمان. راجعها أو ألغِ تحديدها.';

  @override
  String get loudnessProcessingUnavailableOnPlatform =>
      'معالجة ارتفاع الصوت غير متاحة على هذه المنصة.';

  @override
  String get penRefinementUnavailableReviewProposedAccents =>
      'تعذّر تحسين تأكيدات القلم؛ راجع المقترحات المتاحة.';

  @override
  String get shortPointer => 'سهم إشارة قصير';

  @override
  String get saferPenShapeChosenAvoidNearbyArtwork =>
      'اختير شكل تأكيد أكثر ملاءمة لتجنّب الرسومات المجاورة.';

  @override
  String newPenAccentsExistingMarksRetainedHandAppearsDuringDrawingUsingProject(
    Object count,
  ) {
    return 'تأكيدات قلم جديدة: $count. العلامات الحالية محفوظة. تظهر اليد أثناء الرسم وفق إعدادات المشروع.';
  }

  @override
  String get lockedElementMustKeepTimingAppearance =>
      'العنصر المقفل يجب أن يحتفظ بتوقيته وشكله. افتح قفله في المحرر أولًا.';

  @override
  String get localSpeechAnalysisRequiresMacAppleSilicon =>
      'تحليل الصوت المحلي يتطلب جهاز Mac بمعالج Apple Silicon.';

  @override
  String get invalidSynchronizationInput =>
      'أدخل قيمة مزامنة صحيحة ضمن الحدود المسموحة.';

  @override
  String get invalidSpeechEngine => 'محرك تحليل الصوت غير صالح.';

  @override
  String get optionalEmphasisOmittedBecauseItOverlapsArtwork =>
      'استُبعد تأكيد اختياري لأنه يتداخل مع الرسم.';

  @override
  String get synchronizeSceneNarration => 'مزامنة المشهد مع التعليق الصوتي';

  @override
  String get analyzeNarrationPrepareEditablePreview =>
      'حلّل التعليق الصوتي لتجهيز معاينة قابلة للتعديل.';

  @override
  String
  get narrationAnalyzedLocallySceneArtworkTextSentExistingScriptStudioConnectionSemantic =>
      'يُحلّل الصوت محليًا. تُرسل صورة المشهد ونصوصه إلى اتصال استوديو السكريبت الحالي لربط الكلام بالعناصر.';

  @override
  String get addNarration => 'إضافة تعليق صوتي';

  @override
  String get importScript => 'استيراد السكريبت';

  @override
  String get narrationScriptOptional => 'سكريبت التعليق الصوتي (اختياري)';

  @override
  String get recordingTimingAuthority => 'التسجيل هو المرجع المعتمد للتوقيت.';

  @override
  String get speechLanguage => 'لغة التسجيل';

  @override
  String get detectAutomatically => 'تحديد تلقائي';

  @override
  String get allowReviewedSemanticDrawingOrder =>
      'السماح بترتيب الرسم وفق المعنى بعد المراجعة';

  @override
  String get drawingOrderAlsoChangesLayerCompositingReviewOverlappingArtwork =>
      'ترتيب الرسم يؤثر أيضًا على تراكب الطبقات. راجع الرسومات المتداخلة.';

  @override
  String get pinAllExistingElementTimings =>
      'تثبيت توقيتات جميع العناصر الحالية';

  @override
  String get downloadLocalSpeechModel547Mb =>
      'تنزيل نموذج تحليل الصوت المحلي (٥٤٧ ميجابايت)';

  @override
  String get analyzeSynchronize => 'تحليل ومزامنة';

  @override
  String get cancelAnalysis => 'إلغاء التحليل';

  @override
  String get recognizedSpeechTiming => 'الكلام المستخرج وتوقيته';

  @override
  String
  get selectElementsResynchronizeOnlyPartEditedValuesPinnedAutomatically =>
      'حدّد العناصر لإعادة مزامنة هذا الجزء فقط. تُثبّت القيم المعدّلة تلقائيًا.';

  @override
  String get resynchronizeScene => 'إعادة مزامنة المشهد';

  @override
  String get resynchronizeSelection => 'إعادة مزامنة التحديد';

  @override
  String get iReviewedNarrationTimingEmphasisPreview =>
      'راجعت معاينة الصوت والتوقيت والتأكيدات.';

  @override
  String get penEmphasis => 'تأكيد بالقلم';

  @override
  String get pinStart => 'تثبيت البداية';

  @override
  String get pinDuration => 'تثبيت المدة';

  @override
  String get pinEmphasis => 'تثبيت التأكيد';

  @override
  String get emphasis => 'التأكيد';

  @override
  String get cardCorners => 'تحديد زوايا البطاقة';

  @override
  String get firstSpokenWord => 'أول كلمة مرتبطة';

  @override
  String get lastSpokenWord => 'آخر كلمة مرتبطة';

  @override
  String get startS => 'البداية (ث)';

  @override
  String get invalidSpeechTiming => 'توقيت الكلمات غير صالح.';

  @override
  String get invalidSceneSynchronizationPlan => 'خطة مزامنة المشهد غير صالحة.';

  @override
  String get linkElementSpokenPhrase => 'اربط هذا العنصر بعبارة في التسجيل.';

  @override
  String get connectorDependenciesCannotScheduled =>
      'يتعذر ترتيب العناصر المتصلة. راجع روابط الأسهم.';

  @override
  String get drawConnectorAfterBothConnectedElements =>
      'ارسم السهم بعد اكتمال العنصرين المتصلين به.';

  @override
  String get pinnedTimeConflictsConnectedElements =>
      'التوقيت المثبّت يتعارض مع العناصر المتصلة.';

  @override
  String get pinnedTimeOverlapsAnotherPenMovement =>
      'التوقيت المثبّت يتداخل مع حركة قلم أخرى.';

  @override
  String get directAppearanceProposedBecauseDrawingTimeLimited =>
      'اقتراح ظهور مباشر لأن وقت الرسم المتاح محدود.';

  @override
  String get elementStartsTooLateSpokenPhrase =>
      'بداية العنصر متأخرة عن العبارة المرتبطة به.';

  @override
  String get drawingExtendsBeyondSpokenPhrase =>
      'مدة الرسم تتجاوز العبارة المرتبطة به.';

  @override
  String get reviewSpeechElementLink => 'راجع ربط الكلام بهذا العنصر.';

  @override
  String get pinnedEmphasisConflictsAvailableTime =>
      'التأكيد المثبّت يتعارض مع الوقت المتاح.';

  @override
  String get optionalEmphasisOmittedPreserveSpeechSynchronization =>
      'استُبعد تأكيد اختياري للحفاظ على ارتباط الرسم بالكلام.';

  @override
  String get penMovementsExceedNarration =>
      'حركات القلم تتجاوز مدة التعليق الصوتي.';

  @override
  String get resolveSynchronizationConflictsBeforeApplying =>
      'عالج تعارضات المزامنة قبل التطبيق.';

  @override
  String get emphasisOverlapsNearbyArtwork =>
      'التأكيد يتداخل مع رسومات مجاورة.';

  @override
  String get localSpeechAnalysisRequiresMacOs =>
      'تحليل الصوت المحلي يتطلب macOS.';

  @override
  String get speechAnalysisBusy => 'تحليل الصوت مشغول حاليًا.';

  @override
  String get couldNotDownloadSpeechModel => 'تعذّر تنزيل نموذج تحليل الصوت.';

  @override
  String get speechAnalysisCancelled => 'أُلغي تحليل الصوت.';

  @override
  String get invalidSpeechModel => 'نموذج تحليل الصوت غير صالح.';

  @override
  String get invalidSpeechLanguage => 'لغة التسجيل غير صالحة.';

  @override
  String get downloadLocalSpeechModelFirst =>
      'نزّل نموذج تحليل الصوت المحلي أولًا.';

  @override
  String get couldNotAnalyzeRecording => 'تعذّر تحليل التسجيل.';

  @override
  String get signScriptStudioBeforeSynchronizing =>
      'سجّل الدخول إلى استوديو السكريبت قبل المزامنة.';

  @override
  String get sceneSynchronizationRequiresVisualAnalysis =>
      'مزامنة المشهد تتطلب تحليلًا بصريًا.';

  @override
  String get sceneChangedReopenSynchronizationReviewCurrentScene =>
      'تغيّر المشهد. افتح المزامنة من جديد لمراجعة المشهد الحالي.';

  @override
  String get downloadingLocalSpeechModel => 'تنزيل نموذج تحليل الصوت المحلي';

  @override
  String get preparingNarration => 'تجهيز التعليق الصوتي';

  @override
  String get analyzingNarration => 'تحليل التعليق الصوتي';

  @override
  String get understandingScene => 'فهم عناصر المشهد';

  @override
  String get preparingSynchronization => 'تجهيز المزامنة';

  @override
  String get chooseNarrationRecording => 'اختر تسجيل التعليق الصوتي.';

  @override
  String get couldNotSynchronizeScene => 'تعذّرت مزامنة المشهد.';

  @override
  String get onlyOneEmphasisAllowedPoint =>
      'استخدم تأكيدًا واحدًا فقط لهذه النقطة.';

  @override
  String get emphasisMustFollowCompletedTarget =>
      'التأكيد يجب أن يبدأ بعد اكتمال الجزء المستهدف.';

  @override
  String get scriptTooLarge => 'السكريبت أكبر من الحد المسموح.';

  @override
  String get couldNotReadScript => 'تعذّرت قراءة السكريبت.';

  @override
  String get audioTooLarge => 'الصوت أكبر من الحد المسموح.';

  @override
  String get chooseOneMoreDestinations => 'اختر منصة واحدة أو أكثر.';

  @override
  String get exportProject => 'تصدير مشروعك';

  @override
  String get unavailableOnPlatform => 'غير متاح على هذا النظام.';

  @override
  String fps(Object rate) {
    return '$rate إطار/ث';
  }

  @override
  String get platforms => 'للمنصات';

  @override
  String get editingFiles => 'للمونتاج والملفات';

  @override
  String get whereWillYouPublish => 'هتنشر فين؟';

  @override
  String get youTubeVideo => 'فيديو YouTube';

  @override
  String get youTubeShorts => 'YouTube Shorts';

  @override
  String get instagramReels => 'Instagram Reels';

  @override
  String get facebookReels => 'Facebook Reels';

  @override
  String get tikTokVideo => 'فيديو TikTok';

  @override
  String get recommendedDeliverySettingsOriginalProjectStaysUnchanged =>
      'إعدادات إخراج موصى بها. مشروعك الأصلي لا يتغيّر.';

  @override
  String get publishingLimitsDependOnAccountUploadMethod =>
      'حدود النشر تعتمد على الحساب وطريقة الرفع.';

  @override
  String get deliveryDetails => 'تفاصيل الإخراج';

  @override
  String get guidelines => 'الإرشادات الرسمية';

  @override
  String
  get matchingCompositionsPreparedOnceIdenticalDeliverySettingsShareOneFile =>
      'المقاسات المتطابقة تُجهّز مرة واحدة، وإعدادات الإخراج المتطابقة تشترك في ملف واحد.';

  @override
  String get filesSavedLocallyNothingUploadedPlatform =>
      'تُحفظ الملفات على جهازك. لا يتم رفع أي شيء إلى المنصات.';

  @override
  String get prepareRequiredCompositions => 'تجهيز المقاسات المطلوبة';

  @override
  String get prepareApproveComposition => 'تجهيز التوزيع واعتماده';

  @override
  String exportFiles(Object count) {
    return 'تصدير الملفات ($count)';
  }

  @override
  String get platformMp4CannotPreserveTransparencyUseEditingFiles =>
      'MP4 للمنصات لا يحفظ الشفافية. استخدم تبويب المونتاج والملفات.';

  @override
  String get youTubeShortsMustAtMostThreeMinutesChooseYouTubeVideo =>
      'YouTube Shorts لا يتجاوز ثلاث دقائق. اختر فيديو YouTube أو اختصر نسخة من المشروع.';

  @override
  String get prepareApproveRequiredCompositionsFirst =>
      'جهّز التوزيعات المطلوبة واعتمدها أولًا.';

  @override
  String get chooseAtLeastOneDestination => 'اختر وجهة واحدة على الأقل.';

  @override
  String upMinutes(Object minutes) {
    return 'حتى $minutes دقائق';
  }

  @override
  String get outputName => 'اسم نسخة الإخراج';

  @override
  String get enterValidOutputName => 'أدخل اسمًا صالحًا لنسخة الإخراج.';

  @override
  String get cameraMovementsMustConnectSmoothly =>
      'يجب أن تتصل حركات الكاميرا بسلاسة.';

  @override
  String get openLargerPreview => 'فتح معاينة أكبر';

  @override
  String get compositionGuidanceOptional => 'توجيهات التوزيع (اختياري)';

  @override
  String get exampleKeepTitleTogetherCenterDiagram =>
      'مثلًا: حافظ على تماسك العنوان ووسّط الرسم.';

  @override
  String get exportMultipleVersions => 'تصدير عدة نسخ';

  @override
  String get original => 'الأصل';

  @override
  String get cameraMoveFocusesOnArtworkBeforeItAppears =>
      'حركة الكاميرا تركز على رسم قبل ظهوره.';

  @override
  String get outputVersion => 'نسخة الإخراج';

  @override
  String get originalComposition => 'التوزيع الأصلي ✓';

  @override
  String get ready => 'جاهزة';

  @override
  String get needsUpdating => 'تحتاج تحديثًا';

  @override
  String get prepareAnotherSize => 'تجهيز مقاس آخر';

  @override
  String get reviewUpdateOutput => 'مراجعة نسخة الإخراج أو تحديثها';

  @override
  String get removeOutputVersion => 'إزالة نسخة الإخراج';

  @override
  String get prepareOutputVersion => 'تجهيز نسخة إخراج';

  @override
  String get smartPreparation => 'تجهيز ذكي';

  @override
  String get fitIntactArtwork => 'احتواء الرسم كاملًا';

  @override
  String preparingScene(Object count) {
    return 'جارٍ تجهيز المشهد $count';
  }

  @override
  String get approveOutputVersion => 'اعتماد نسخة الإخراج';

  @override
  String
  get artworkAudioSharedVersionOnlyChangesCompositionReviewEverySceneBeforeApproval =>
      'الرسم والصوت مشتركان مع الأصل. هذه النسخة تغيّر التكوين فقط. راجع كل المشاهد قبل الاعتماد.';

  @override
  String get iReviewedCompositionLetteringRelationshipsEveryScene =>
      'راجعت التوزيع والكتابة والعلاقات بين العناصر في كل المشاهد.';

  @override
  String get outputNeedsUpdatingSourceProjectChanged =>
      'تحتاج هذه النسخة إلى تحديث؛ تغير المشروع الأصلي.';

  @override
  String get invalidOutputDimensions => 'أبعاد الإخراج غير صالحة.';

  @override
  String get outputMustRetainEverySceneExactlyOnce =>
      'يجب الحفاظ على كل المشاهد دون حذف أو تكرار.';

  @override
  String get outputMustRetainEveryElementExactlyOnce =>
      'يجب الحفاظ على كل العناصر دون حذف أو تكرار.';

  @override
  String get invalidElementPlacement => 'موضع العنصر غير صالح.';

  @override
  String get someArtworkLiesOutsideOutputFrame =>
      'بعض عناصر الرسم خارج كادر الإخراج.';

  @override
  String get keepGroupedArtworkTogether => 'حافظ على تماسك عناصر المجموعة.';

  @override
  String get sceneHasManualCameraMovementKeepLayoutTogetherReviewCameraFirst =>
      'هذا المشهد يحتوي على كاميرا يدوية. حافظ على تماسك توزيعه أو راجع الكاميرا أولًا.';

  @override
  String get manualCameraMovementMustPreserved =>
      'يجب الحفاظ على حركة الكاميرا اليدوية.';

  @override
  String get cameraTimingMustStayInsideOriginalScene =>
      'يجب أن تبقى حركة الكاميرا ضمن مدة المشهد الأصلية.';

  @override
  String get cameraFramingMustStayInsideOutput =>
      'يجب أن يبقى كادر الكاميرا داخل مساحة الإخراج.';

  @override
  String get visualPlanningUnavailable => 'التخطيط البصري غير متاح.';

  @override
  String get couldNotPrepareOutput => 'تعذر تجهيز نسخة الإخراج.';

  @override
  String
  get smartPreparationFailedSavedVersionsUnchangedRetryFitIntactArtwork =>
      'تعذر التجهيز الذكي. النسخ المحفوظة لم تتغير. أعد المحاولة أو اختر احتواء الرسم كاملًا.';

  @override
  String upClipsMbPerScene(Object count, Object size) {
    return 'حتى $count مقطعًا و$size ميجابايت لكل مشهد.';
  }

  @override
  String seconds(Object time) {
    return '$time ثانية';
  }

  @override
  String get editAudio => 'تعديل الصوت';

  @override
  String get saveTrim => 'حفظ القص';

  @override
  String get resetTrim => 'إعادة ضبط القص';

  @override
  String get previewOriginalAudio => 'معاينة الصوت الأصلي';

  @override
  String get audioPlayhead => 'مؤشر تشغيل الصوت';

  @override
  String playheadS(Object time) {
    return 'مؤشر التشغيل: $time ث';
  }

  @override
  String keptDurationS(Object duration) {
    return 'مدة الجزء المحفوظ: $duration ث';
  }

  @override
  String get dragTrimHandlesKeepRangeMovePlayheadAuditionAnyPoint =>
      'اسحب مقبضي القص لتحديد الجزء المحفوظ، وحرّك مؤشر التشغيل لمعاينة أي نقطة.';

  @override
  String get replaceAudio => 'استبدال الصوت';

  @override
  String get reorderAudioClips => 'ترتيب مقاطع الصوت';

  @override
  String get chooseOneMoreRecordingsAddScene =>
      'اختر تسجيلًا واحدًا أو أكثر لإضافته إلى هذا المشهد.';

  @override
  String get sceneAudioClips => 'مقاطع صوت المشهد';

  @override
  String get manageSceneAudioClips => 'إدارة مقاطع صوت المشهد';

  @override
  String get addAudioClips => 'إضافة مقاطع صوت';

  @override
  String
  get addRecordingsReviewTheirOrderThenApplyOnceChangesRemainDraftUntil =>
      'أضف التسجيلات وراجع ترتيبها ثم طبّق التغييرات. تظل التعديلات مسودة حتى التطبيق.';

  @override
  String get arrangeClipsConsecutively => 'ترتيب المقاطع بالتتابع';

  @override
  String startsAtSDurationS(Object start, Object duration) {
    return 'البداية $startث · المدة $durationث';
  }

  @override
  String get startSceneSeconds => 'البداية داخل المشهد (ثوانٍ)';

  @override
  String get extendSceneHoldFitAudio => 'إطالة بقاء المشهد ليستوعب الصوت';

  @override
  String audioImportFailed(Object files) {
    return 'تعذر استيراد الصوت: $files';
  }

  @override
  String get unableImportAudio => 'تعذر استيراد الصوت.';

  @override
  String get tooManyAudioClips => 'عدد مقاطع الصوت يتجاوز الحد المسموح.';

  @override
  String get invalidAudioTiming => 'توقيت الصوت غير صالح.';

  @override
  String get voiceoverClipsCannotOverlap =>
      'لا يمكن تداخل مقاطع التعليق الصوتي.';

  @override
  String get audioStillLoading => 'جارٍ تحميل الصوت.';

  @override
  String get sceneChangedReopenAudioEditing =>
      'تغيّر المشهد. افتح تحرير الصوت من جديد.';

  @override
  String get audioExceedsSceneExtendSceneHoldAdjustTiming =>
      'الصوت يتجاوز مدة المشهد. أطِل بقاء المشهد أو عدّل توقيت الصوت.';

  @override
  String secondsAbbreviationValue(Object seconds) {
    return '$secondsث';
  }

  @override
  String get reviewRepairedScene => 'مراجعة المشهد بعد الإصلاح';

  @override
  String get markEntireElement => 'تحديد العنصر كاملًا';

  @override
  String get describeEachMarkedElementBeforeBatchGeneration =>
      'اكتب وصفًا لكل عنصر محدد قبل توليد المجموعة.';

  @override
  String get allowReplacingExistingPixelsInsideArea =>
      'السماح باستبدال البكسلات الأصلية داخل المنطقة المحددة';

  @override
  String
  get useDamagedCutEdgesPixelsOutsideMarkedAreaRemainProtectedReviewAgain =>
      'استخدمه لحواف القص التالفة. البكسلات خارج المنطقة محمية دائمًا. راجع النتيجة مجددًا بعد تغيير هذا الاختيار.';

  @override
  String get generateAllMarkedProposals => 'توليد اقتراحات لكل المناطق المحددة';

  @override
  String get couldNotOpenArtworkCompletionTryAgain =>
      'تعذّر فتح استكمال العناصر. حاول مرة أخرى.';

  @override
  String get completeSelectedArtworkAi =>
      'استكمال العناصر المحددة بالذكاء الاصطناعي';

  @override
  String
  get markTransparentMissingAreasDescribeMissingPartExistingPixelsProtectedByDefault =>
      'حدّد المناطق الشفافة الناقصة وصف الجزء المطلوب. البكسلات الأصلية محمية افتراضيًا. التفاصيل المخفية تقديرية؛ راجع كل اقتراح قبل التطبيق.';

  @override
  String get originalDragMarkRepairArea => 'الأصل · اسحب لتحديد منطقة الإصلاح';

  @override
  String get proposedDrawingInspectBeforeApproval =>
      'الرسم المقترح · راجعه قبل الاعتماد';

  @override
  String get describeMissingPart => 'صف الجزء الناقص';

  @override
  String get iReviewedApproveElement => 'راجعت هذا العنصر وأعتمد نتيجته';

  @override
  String get generateRepairProposal => 'توليد اقتراح إصلاح';

  @override
  String get applyApprovedRepairs => 'تطبيق الإصلاحات المعتمدة';

  @override
  String get projectChangedReopenArtworkCompletion =>
      'تغيّر المشروع. افتح استكمال العناصر من جديد.';

  @override
  String get selectVisibleUnlockedReferenceImagesOnly =>
      'حدّد صورًا مرجعية ظاهرة وغير مقفلة فقط، بحد أقصى ثمانية عناصر.';

  @override
  String get unablePrepareSafeRepairOriginalArtworkUnchanged =>
      'تعذر تجهيز إصلاح آمن. الرسم الأصلي لم يتغير.';

  @override
  String get ideasStartLine => 'أفكارك تبدأ بخط';

  @override
  String ideas(Object highlight) {
    return 'أفكارك $highlight';
  }

  @override
  String get startLine => 'تبدأ بخط';

  @override
  String get turnIdeasIntoDrawnVideo => 'حوّل أفكارك إلى فيديو مرسوم';

  @override
  String get continueWhereYouLeftOff => 'تابع من حيث توقفت';

  @override
  String get restore => 'استعادة';

  @override
  String get searchProjects => 'البحث في المشاريع…';

  @override
  String get noMatchingProjects => 'لا توجد مشاريع مطابقة للبحث';

  @override
  String get startupSound => 'صوت الافتتاح';

  @override
  String get preparingDrawingSpace => 'نجهّز مساحة الرسم…';

  @override
  String get unablePrepareDrawingSpace => 'تعذر تجهيز مساحة الرسم';

  @override
  String get drawingOrderContainsDuplicateElements =>
      'لا يمكن ترتيب عناصر بمعرّفات مكررة.';

  @override
  String get drawingOrder => 'ترتيب الرسم';

  @override
  String get orderWholeScene => 'ترتيب المشهد كاملًا';

  @override
  String get orderSelection => 'ترتيب التحديد';

  @override
  String remainingElements(Object count) {
    return 'العناصر المتبقية: $count';
  }

  @override
  String get undoLastChoice => 'تراجع عن آخر اختيار';

  @override
  String get restartOrder => 'إعادة البدء';

  @override
  String get selectedElementsKeepTheirSlotsClicksChangeTheirOrderWithinSlots =>
      'تحتفظ العناصر المحددة بخاناتها؛ النقر يغيّر ترتيبها داخل هذه الخانات.';

  @override
  String get clickedElementsDrawFirstRemainingElementsKeepTheirRelativeOrder =>
      'تُرسم العناصر التي تنقرها أولًا؛ والبقية تحتفظ بترتيبها النسبي.';

  @override
  String
  get visibleGroupMembersKeepTheirRelativeOrderHiddenElementsKeepTheirPositions =>
      'أعضاء الجروب الظاهرون يحتفظون بترتيبهم النسبي؛ والمخفيون يحتفظون بمواضعهم.';

  @override
  String drawingOrderDescription(Object order, Object name) {
    return 'ترتيب الرسم $order: $name';
  }

  @override
  String get drawingOrderChangedStartAgain =>
      'تغيّر المشهد أو ترتيب الرسم. ابدأ من جديد.';

  @override
  String get drawingOrderRequiresUniqueGraphicIds =>
      'لا يمكن ترتيب عناصر بمعرّفات مكررة.';

  @override
  String get textChangedRemovedReopenItEditLatestVersion =>
      'تم تغيير هذا النص أو حذفه. افتحه مجددًا لتعديل النسخة الحالية.';

  @override
  String get displayPlaybackRange => 'نطاق العرض والتشغيل';

  @override
  String get playProject => 'تشغيل المشروع';

  @override
  String get playScene => 'تشغيل المشهد';

  @override
  String get previewSelection => 'معاينة التحديد';

  @override
  String get cameraEditDiscardedBecauseProjectChanged =>
      'أُلغي تعديل الكاميرا لأن المشروع تغيّر. افتح المحرر مجددًا.';

  @override
  String get enableCameraMovement => 'تفعيل حركة الكاميرا';

  @override
  String get backLibrary => 'العودة للمكتبة';

  @override
  String get focusOnElements => 'تركيز على عناصر';

  @override
  String get freeMovement => 'حركة حرة';

  @override
  String get advanced => 'إعدادات متقدمة';

  @override
  String get enabled => 'مفعّل';

  @override
  String get cameraTimesRelativeCurrentScene =>
      'توقيت الكاميرا محسوب من بداية المشهد الحالي.';

  @override
  String
  get framingPreviewShowsCompletedArtworkScenePlaybackKeepsDrawingTiming =>
      'معاينة الكادر تعرض الرسم مكتملًا. تشغيل المشهد يحافظ على توقيت الرسم.';

  @override
  String get startFrame => 'إطار البداية';

  @override
  String get endFrame => 'إطار النهاية';

  @override
  String get useCurrentView => 'استخدام العرض الحالي';

  @override
  String get movementDurationS => 'مدة الحركة (ث)';

  @override
  String get returnPreviousView => 'العودة للوضع السابق';

  @override
  String get previewMovement => 'معاينة الحركة';

  @override
  String get saveMovement => 'حفظ الحركة';

  @override
  String get deleteMovement => 'حذف الحركة';

  @override
  String get addCameraMovement => 'إضافة حركة كاميرا';

  @override
  String get showPlayhead => 'الانتقال لمؤشر التشغيل';

  @override
  String get displayedPeriod => 'الفترة المعروضة';

  @override
  String get loopRange => 'تكرار النطاق';

  @override
  String get adjustPreviewRange => 'تعديل نطاق المعاينة';

  @override
  String get project => 'المشروع';

  @override
  String get scene => 'المشهد';

  @override
  String get selection => 'التحديد';

  @override
  String get fitProject => 'المشروع كاملًا';

  @override
  String get fitCurrentScene => 'المشهد الحالي';

  @override
  String get fitSelection => 'التحديد';

  @override
  String get timelineView => 'عرض الزمن';

  @override
  String get visibleTime => 'الفترة الظاهرة';

  @override
  String get resizeTimeline => 'تغيير ارتفاع المسارات';

  @override
  String get dragResizeArrowKeysWhenFocused =>
      'اسحب لتغيير الارتفاع · استخدم الأسهم عند التحديد';

  @override
  String get time => 'الزمن';

  @override
  String get voiceover => 'التعليق الصوتي';

  @override
  String get camera => 'الكاميرا';

  @override
  String get scenes => 'المشاهد';

  @override
  String get drawingSound => 'صوت الرسم';

  @override
  String get backgroundMusic => 'الموسيقى الخلفية';

  @override
  String get showLayers => 'إظهار في الطبقات';

  @override
  String get focusOnSelection => 'تركيز على التحديد';

  @override
  String get spaceAroundSelection => 'المساحة حول التحديد';

  @override
  String get updateFramingElements => 'تحديث الكادر من العناصر';

  @override
  String get missingFocusTargets => 'أهداف التركيز غير موجودة';

  @override
  String get someFocusTargetsMissingSavedFramingPreserved =>
      'بعض أهداف التركيز غير موجودة. الكادر المحفوظ لم يتغير.';

  @override
  String get hiddenTargetsExcludedWhenUpdatingFraming =>
      'العناصر المخفية لا تدخل في تحديث الكادر.';

  @override
  String get noVisibleFocusTargetsRemainSavedMotionCanStillPlayRemoved =>
      'لم تبقَ أهداف ظاهرة. يمكن تشغيل الحركة المحفوظة أو حذفها.';

  @override
  String get selectAtLeastOneVisibleElement =>
      'حدّد عنصرًا ظاهرًا واحدًا على الأقل.';

  @override
  String get selectionHasNoValidFocusBounds =>
      'لا يمكن حساب حدود تركيز صالحة لهذا التحديد.';

  @override
  String get waitSceneFinishLoading => 'انتظر اكتمال تحميل المشهد.';

  @override
  String get selectionExceedsSupportedCameraFramingRange =>
      'التحديد يتجاوز نطاق التأطير الذي تدعمه الكاميرا.';

  @override
  String
  get framingCapturedWhenAppliedMovingElementsChangingTimingUngroupingDoesNotChange =>
      'يُحفظ الكادر عند التطبيق. تحريك العناصر أو تغيير توقيتها أو فك التجميع لا يغيّره. حدّث الكادر صراحةً لاستخدام العناصر الحالية.';

  @override
  String get focus => 'تركيز';

  @override
  String get scenePlayback => 'تشغيل المشهد';

  @override
  String get projectPlayback => 'تشغيل المشروع';

  @override
  String get adjustTimingSeeFraming => 'اضبط التوقيت لعرض التأطير';

  @override
  String get checkHighlightedSettings => 'راجع الإعدادات المشار إليها.';

  @override
  String get focusDisabled => 'التركيز معطّل';

  @override
  String get savedCameraEffect => 'تأثير كاميرا محفوظ في المشروع';

  @override
  String get spaceAroundElement => 'المساحة حول العنصر';

  @override
  String get returnTransitionS => 'مدة الرجوع (ث)';

  @override
  String get effectEndsAt => 'ينتهي التأثير عند';

  @override
  String get enableFocusEffect => 'تفعيل تأثير التركيز';

  @override
  String get disableWithoutRemovingSettings => 'تعطيل مع الاحتفاظ بالإعدادات';

  @override
  String get removeFocusEffect => 'إزالة تأثير التركيز';

  @override
  String get previewMotion => 'معاينة الحركة';

  @override
  String get showFraming => 'عرض التأطير';

  @override
  String get motionPreviewNotSaved => 'معاينة الحركة · غير محفوظة';

  @override
  String get videoFramingEditorGuide => 'إطار الفيديو · دليل للمحرر فقط';

  @override
  String get temporaryPlaybackAudio => 'تشغيل مؤقت · مع الصوت';

  @override
  String get rangeStart => 'البداية';

  @override
  String get rangeEnd => 'النهاية';

  @override
  String get fitRange => 'تكبير النطاق';

  @override
  String get fullTimeline => 'الوقت الكامل';

  @override
  String get timeAroundSelection => 'الوقت حول الجزء المحدد';

  @override
  String get loopOn => 'التكرار مفعّل';

  @override
  String get loopOff => 'التكرار متوقف';

  @override
  String get cameraStaysFocusedUntilSceneEndsLaterCameraEffectsNotAllowed =>
      'تظل الكاميرا مركّزة حتى نهاية المشهد؛ لا يمكن إضافة حركة كاميرا لاحقة دون تفعيل الرجوع.';

  @override
  String get focusOnElement => 'ركّز عليه';

  @override
  String get previewSelectedSegment => 'معاينة الجزء المحدد';

  @override
  String get previewRange => 'نطاق المعاينة';

  @override
  String get loopSegment => 'تكرار الجزء';

  @override
  String get focusTransitionS => 'مدة الانتقال للتركيز (ث)';

  @override
  String get focusHoldS => 'مدة التركيز (ث)';

  @override
  String get returnStartingCamera => 'الرجوع لوضع الكاميرا عند البداية';

  @override
  String get frameElementSmoothlyThenOptionallyReturn =>
      'قرّب الكاميرا بسلاسة على العنصر، مع إمكانية الرجوع.';

  @override
  String
  get framingCapturedWhenAppliedMovingElementChangingTimingLaterDoesNotMove =>
      'يُحفظ موضع التركيز وقت التطبيق. تحريك العنصر أو تغيير توقيته لاحقًا لا يغيّر هذا التأثير.';

  @override
  String get temporaryPlaybackRangeProjectExportStayUnchanged =>
      'نطاق تشغيل مؤقت؛ لا يغيّر المشروع أو إعدادات التصدير.';

  @override
  String get beforeSelectionS => 'قبل الجزء المحدد (ث)';

  @override
  String get afterSelectionS => 'بعد الجزء المحدد (ث)';

  @override
  String get enterValidTime => 'أدخل وقتًا صحيحًا.';

  @override
  String get invalidFocusTiming => 'توقيت التركيز غير صحيح.';

  @override
  String get selectOneVisibleElement => 'حدّد عنصرًا واحدًا ظاهرًا.';

  @override
  String get elementHasNoValidFocusBounds =>
      'لا يمكن حساب حدود التركيز لهذا العنصر.';

  @override
  String get focusOverlapsExistingCameraEffectChooseAnotherTime =>
      'التركيز يتعارض مع حركة كاميرا موجودة. اختر وقتًا آخر.';

  @override
  String get cameraHasInvalidStartState => 'وضع الكاميرا عند البداية غير صالح.';

  @override
  String get noPlayableSegmentAvailable => 'لا يوجد جزء صالح للتشغيل.';

  @override
  String get previewEndMustFollowStart =>
      'نهاية المعاينة يجب أن تكون بعد البداية.';

  @override
  String get selectVisibleElementPreview => 'حدّد عنصرًا ظاهرًا لمعاينته.';

  @override
  String get invalidPreviewMargin => 'وقت هامش المعاينة غير صحيح.';

  @override
  String get moveOnly => 'نقل فقط';

  @override
  String get dragSelectedElementsWithoutResizing =>
      'اسحب العناصر المحددة دون تغيير حجمها';

  @override
  String get deleteSelectedElements => 'حذف العناصر المحددة';

  @override
  String get favorites => 'المفضلة';

  @override
  String get addFavorites => 'إضافة للمفضلة';

  @override
  String get removeFavorites => 'إزالة من المفضلة';

  @override
  String get starShapeFindItHere => 'اضغط نجمة أي شكل ليظهر هنا.';

  @override
  String get browseShapes => 'تصفح الأشكال';

  @override
  String get couldNotSaveFavoritesTryAgain =>
      'تعذر حفظ المفضلة. حاول مرة أخرى.';

  @override
  String get editShape => 'تعديل الشكل';

  @override
  String get curvature => 'الانحناء';

  @override
  String get arrowheadSize => 'حجم رأس السهم';

  @override
  String get reverseArrowDirection => 'عكس اتجاه السهم';

  @override
  String get resetShape => 'استعادة الشكل الأصلي';

  @override
  String get dragHandlesUseControlsBelow =>
      'اسحب المقابض أو استخدم أدوات التحكم أدناه.';

  @override
  String get lockImageLayersThenUsePenLineArrowToolAboveItAnnotations =>
      'اقفل الصورة من الطبقات، ثم استخدم القلم أو الخط أو السهم فوقها. تُرسم التعليقات بالتتابع ولكل منها تأخير ومدة رسم. حدّد الصورة والتعليق واختر تجميع لتحريكهما أو تحجيمهما معًا.';

  @override
  String get importPngJpeg => 'استيراد PNG / JPEG';

  @override
  String get imageSettings => 'إعدادات الصورة';

  @override
  String
  get imagesFollowDrawingOrderRemainVisibleUntilSceneEndsDurationControlsEntrance =>
      'الصور تتبع ترتيب الرسم وتظل ظاهرة حتى نهاية المشهد. المدة تتحكم في ظهور العنصر.';

  @override
  String get instant => 'ظهور مباشر';

  @override
  String get imageReveal => 'كشف الصورة تدريجيًا';

  @override
  String get imageTiming => 'توقيت الصورة';

  @override
  String get imageFrameBackground => 'إطار الصورة وخلفيتها';

  @override
  String get imagePaddingPx => 'المسافة الداخلية (بكسل)';

  @override
  String get cornerRadiusPx => 'استدارة الحواف (بكسل)';

  @override
  String get frameWidthPx => 'سمك الإطار (بكسل)';

  @override
  String get frameColor => 'لون الإطار';

  @override
  String get imageBackground => 'خلفية الصورة';

  @override
  String get dragOnOriginalImageCropOriginalKept =>
      'اسحب فوق الصورة الأصلية لتحديد القص. تُحفظ الصورة الأصلية دون تغيير.';

  @override
  String get resetCrop => 'إلغاء القص';

  @override
  String get cropLeft => 'القص من اليسار (%)';

  @override
  String get cropTop => 'القص من الأعلى (%)';

  @override
  String get cropWidth => 'عرض القص (%)';

  @override
  String get cropHeight => 'ارتفاع القص (%)';

  @override
  String get couldNotApplyImageSettings => 'تعذر تطبيق إعدادات الصورة';

  @override
  String get couldNotLoadImage => 'تعذر تحميل الصورة';

  @override
  String get dragReorderScenes => 'اسحب لترتيب المشاهد';

  @override
  String get couldNotCompleteProjectActionPleaseTryAgain =>
      'تعذر إكمال الإجراء. حاول مرة أخرى.';

  @override
  String get repairUpdateApprovedArtwork => 'إصلاح الرسومات المعتمدة وتحديثها';

  @override
  String
  get detailedElementAnalysisTimedOutSavedArtworkUnchangedRetrySelectAnimationRegions =>
      'انتهت مهلة تحليل العناصر التفصيلي. الرسومات المحفوظة لم تتغير. أعد المحاولة أو حدّد مناطق التحريك يدويًا.';

  @override
  String
  get analyzingDetailedElementBoundariesMayTakeSeveralMinutesYouCanCancelSaved =>
      'جارٍ تحليل حدود العناصر بالتفصيل. قد يستغرق ذلك عدة دقائق ويمكنك إلغاء العملية. الرسومات المحفوظة لم تتغير.';

  @override
  String get numberScenes => 'عدد المشاهد';

  @override
  String get fromScript => 'حسب الاسكريبت';

  @override
  String get betweenScenes => 'الانتقال بين المشاهد';

  @override
  String get projectTransition => 'انتقال المشروع';

  @override
  String get cutEmptyBoard => 'قطع إلى سبورة فارغة';

  @override
  String get fadeEmptyBoard => 'تلاشي إلى سبورة فارغة';

  @override
  String get wipeEmptyBoard => 'مسح إلى سبورة فارغة';

  @override
  String
  get eachSceneGetsSeparateFullResolutionImageGenerateApproveEachSceneThen =>
      'لكل مشهد صورة مستقلة بالدقة الكاملة. ولّد كل مشهد واعتمده، ثم أضف المشاهد بالترتيب.';

  @override
  String get planningAgainKeepsApprovedScenesAddsNewPlanUseAddSceneContinue =>
      'إعادة التخطيط تُبقي المشاهد المعتمدة وتضيف خطة جديدة. استخدم إضافة مشهد لتكملة التسلسل الحالي.';

  @override
  String get describeNextScene => 'صف المشهد التالي';

  @override
  String get addScene => 'إضافة مشهد';

  @override
  String get approvedScenes => 'المشاهد المعتمدة';

  @override
  String get onlyApprovedScenesAdded => 'تُضاف المشاهد المعتمدة فقط.';

  @override
  String get planDidNotMatchRequestedSceneCountChooseCountPlanAgainSaved =>
      'الخطة لم تطابق عدد المشاهد المطلوب. اختر العدد وأعد التخطيط. الرسومات المحفوظة لم تتغير.';

  @override
  String get signChatGptScriptStudioThenRetrySavedArtworkUnchanged =>
      'سجّل الدخول إلى ChatGPT من استوديو الاسكريبت، ثم أعد المحاولة. الرسومات المحفوظة لم تتغير.';

  @override
  String
  get imageServiceRejectedAuthenticationAfterReconnectingYouNotSignedOutTryAgain =>
      'رفضت خدمة الصور بيانات الاعتماد بعد إعادة الاتصال. لم يتم تسجيل خروجك. حاول لاحقًا. الرسومات المحفوظة لم تتغير.';

  @override
  String get imageGenerationLimitReachedWaitItResetSavedArtworkUnchanged =>
      'وصلت إلى حد توليد الصور. انتظر تجدد الحد. الرسومات المحفوظة لم تتغير.';

  @override
  String get saveBoardSnapshotPng4k => 'حفظ لقطة الرسم (PNG، 4K أو أعلى)';

  @override
  String get savingSnapshot => 'جارٍ حفظ اللقطة...';

  @override
  String get snapshotSaved => 'تم حفظ اللقطة';

  @override
  String get selectMove => 'تحديد وتحريك';

  @override
  String get freehandPen => 'قلم حر';

  @override
  String get drawLine => 'رسم خط';

  @override
  String get drawArrow => 'رسم سهم';

  @override
  String get drawRectangle => 'رسم مستطيل';

  @override
  String get drawEllipse => 'رسم دائرة أو بيضاوي';

  @override
  String get swoopingUnderline => 'خط تأكيد منحني';

  @override
  String get wavyUnderline => 'خط متموج';

  @override
  String get zigzagUnderline => 'خط متعرج';

  @override
  String get hatching => 'تهشير';

  @override
  String get looseOvalRing => 'دائرة تحديد حرة';

  @override
  String get bottomBracket => 'إطار سفلي';

  @override
  String get checkmark => 'علامة صح';

  @override
  String get crossMark => 'علامة ×';

  @override
  String get spiral => 'لفة حلزونية';

  @override
  String get cornerFrame => 'زوايا تحديد';

  @override
  String get chooseShapeThenDragOnCanvas =>
      'اختر شكلًا، ثم اسحب على لوحة الرسم لتحديد حجمه';

  @override
  String get doodlePresets => 'أشكال الشخبطة';

  @override
  String get doodleLibrary => 'مكتبة الأشكال';

  @override
  String get underlines => 'خطوط التأكيد';

  @override
  String get arrows => 'الأسهم';

  @override
  String get framesBrackets => 'الإطارات والأقواس';

  @override
  String get marksAccents => 'العلامات والزخارف';

  @override
  String get shadingTexture => 'التظليل';

  @override
  String get doubleUnderline => 'خط تأكيد مزدوج';

  @override
  String get loopingFlourish => 'خط بلفة';

  @override
  String get scribbleGround => 'شخبطة أرضية';

  @override
  String get curvedArrow => 'سهم منحني';

  @override
  String get emphasisRays => 'علامات تأكيد';

  @override
  String get underbrace => 'قوس سفلي';

  @override
  String get savedPalettes => 'لوحات الألوان المحفوظة';

  @override
  String get loadingPalettes => 'تحميل لوحات الألوان';

  @override
  String get couldNotLoadPalettes => 'تعذر تحميل لوحات الألوان';

  @override
  String get couldNotSavePalettes => 'تعذر حفظ لوحات الألوان';

  @override
  String get savePalette => 'حفظ لوحة ألوان';

  @override
  String get paletteName => 'اسم لوحة الألوان';

  @override
  String get deletePalette => 'حذف لوحة الألوان';

  @override
  String get deletePaletteConfirmation => 'حذف لوحة الألوان؟';

  @override
  String get saveCurrentRecentColorsAsNamedPalette =>
      'احفظ اللون الحالي وآخر الألوان في لوحة باسم تختاره.';

  @override
  String get includesCurrentRecentColorsSavedSeparatelyDrawing =>
      'تضم اللون الحالي وآخر الألوان، وتُحفظ بشكل مستقل عن الرسم.';

  @override
  String get up12PalettesDeleteOneSaveAnother =>
      'حتى ١٢ لوحة. احذف لوحة لحفظ أخرى.';

  @override
  String get enterPaletteNameUp40Characters =>
      'أدخل اسمًا للوحة الألوان (حتى ٤٠ حرفًا)';

  @override
  String get paletteNameAlreadyExists => 'توجد لوحة ألوان بهذا الاسم بالفعل';

  @override
  String get recentColors => 'آخر الألوان';

  @override
  String get couldNotSaveRecentColors => 'تعذر حفظ آخر الألوان';

  @override
  String get customColor => 'لون مخصص';

  @override
  String get hue => 'درجة اللون';

  @override
  String get colorSaturationBrightness => 'تشبع اللون وسطوعه';

  @override
  String get enterSixHexDigits => 'أدخل ست خانات لكود HEX';

  @override
  String get drawingColor => 'لون الرسم';

  @override
  String get drawingThickness => 'سمك الرسم';

  @override
  String get finishDrawing => 'إنهاء الرسم';

  @override
  String get imageRegionApproveSvgConversionHandDrawing =>
      'منطقة صورة: حوّلها إلى SVG واعتمدها للرسم باليد.';

  @override
  String get addImagesApprovedSvgImagesHaveNoPenPaths =>
      'إضافة الصور وSVG المعتمد — الصور بلا مسارات قلم';

  @override
  String get addApprovedSvgElementsProject =>
      'إضافة عناصر SVG المعتمدة للمشروع';

  @override
  String get reviewSvgDetail => 'مراجعة تفاصيل SVG';

  @override
  String
  get imagesAppearCompleteUnlessImageAnimationEnabledProjectSettingsWhenRegionsExist =>
      'تظهر الصور كاملة إلا عند تفعيل تحريك الصور في إعدادات المشروع. عند تحديد مناطق تُضاف تلك المناطق فقط. مناطق SVG المعتمدة تستخدم إعدادات الرسم المتجه المعتادة.';

  @override
  String get suggestDetailedElementRegions => 'اقتراح تقسيم تفصيلي للعناصر';

  @override
  String get convertRegionsDetailedSvgLocally =>
      'تحويل المناطق إلى SVG تفصيلي محليًا';

  @override
  String
  get reviewRegionBoundariesBeforeConvertingSvgTracingPreservesDetailApproximatelyPaperBackgrounds =>
      'راجع حدود العناصر قبل التحويل. يحافظ تتبّع SVG على التفاصيل بصورة تقريبية وتبقى الخلفيات الورقية. اعتمد معاينة كل عنصر على حدة.';

  @override
  String get vectorPreviewNotYetApproved => 'معاينة متجهة — لم تُعتمد بعد';

  @override
  String get approvedSvgElement => 'عنصر SVG معتمد';

  @override
  String get approveSvgElement => 'اعتماد عنصر SVG';

  @override
  String get exportApprovedSvgElements => 'تصدير عناصر SVG المعتمدة';

  @override
  String get animateReferenceImages => 'تحريك ظهور صور المرجع';

  @override
  String get offShowEachImageImmediatelyOnUseSelectedEntranceStyle =>
      'عند الإيقاف: تظهر كل صورة كاملة فورًا. عند التفعيل: يُستخدم أسلوب الظهور المختار.';

  @override
  String get unableOpenVisualReferenceStudioProjectUnchanged =>
      'تعذر فتح استوديو المرجع البصري. مشروعك لم يتغير.';

  @override
  String get couldNotSaveDirectorProfileSelectionArtworkUnchanged =>
      'تعذّر حفظ بروفايل مخرج الفيديو. اختيارك ورسوماتك لم تتغير.';

  @override
  String get visualReferenceStudio => 'استوديو المرجع البصري';

  @override
  String
  get useChatGptConnectionChooseVisualReferenceOnceThenReviewEachGenerated =>
      'باستخدام اتصال ChatGPT. اختر المرجع البصري مرة واحدة، ثم راجع كل صورة مولّدة قبل اعتمادها.';

  @override
  String get chooseVisualReference => 'اختيار المرجع البصري';

  @override
  String get planReferenceScenes => 'تخطيط مشاهد بالمرجع';

  @override
  String get candidatePreviewApprovedArtworkUnchanged =>
      'معاينة مقترحة — الرسومات المعتمدة محفوظة';

  @override
  String get approveImage => 'اعتماد هذه الصورة';

  @override
  String
  get regionsRetainOriginalPixelsPaperBackgroundTheyRevealAsImagesNotPen =>
      'المناطق تحتفظ ببكسلات الصورة وخلفيتها الورقية. الحركة كشف للصورة وليست مسارات قلم. عند تحديد مناطق ستُضاف المناطق المحددة فقط.';

  @override
  String get dragOverRegionImage => 'اسحب لتحديد منطقة في الصورة';

  @override
  String get selectAnimationRegions => 'تحديد مناطق التحريك';

  @override
  String get nameImageRegion => 'اسم منطقة الصورة';

  @override
  String get describeImageRevision => 'صف التعديل المطلوب على الصورة';

  @override
  String get describeSceneRevision => 'صف التعديل المطلوب على المشهد';

  @override
  String get generateSceneReference => 'إنشاء مشهد بالمرجع';

  @override
  String get proposeSceneRevision => 'اقتراح تعديل للمشهد';

  @override
  String get generateImageReference => 'توليد صورة بالمرجع';

  @override
  String get proposeImageRevision => 'اقتراح تعديل للصورة';

  @override
  String get reviseSelectedElement => 'تعديل العنصر المحدد';

  @override
  String get removeRegion => 'إزالة المنطقة';

  @override
  String get approveElementRevision => 'اعتماد تعديل العنصر';

  @override
  String get addApprovedImagesProject => 'إضافة الصور المعتمدة للمشروع';

  @override
  String get stopImageGeneration => 'إيقاف توليد الصورة';

  @override
  String
  get approvedImagesConvertAutomaticallySvgWhenAddedReadyPenDrawingRegionsEach =>
      'تتحول الصور المعتمدة تلقائيًا إلى SVG عند الإضافة، جاهزة للرسم بالقلم. عند التقسيم، تصبح كل منطقة عنصر SVG مستقلًا قابلًا للتعديل.';

  @override
  String
  get addingConvertsApprovedImagesSvgLocallyNewConversionsRemoveNearWhiteExterior =>
      'الإضافة تحوّل الصور المعتمدة إلى SVG محليًا. التحويلات الجديدة تزيل الخلفيات الخارجية القريبة من الأبيض وتحافظ على المناطق البيضاء المغلقة. راجع الحواف الفاتحة والتظليل قبل الاستخدام.';

  @override
  String get convertsAutomaticallySvgWhenAdded =>
      'تتحول تلقائيًا إلى SVG عند الإضافة.';

  @override
  String
  get elementSeparationCouldNotFinishApprovedImagesCompletedElementsSavedContinueRetry =>
      'تعذر إكمال فصل العناصر. الصور المعتمدة والعناصر المكتملة محفوظة. اضغط التجهيز مجددًا لاستكمال باقي المشاهد.';

  @override
  String get clearRecentProjects => 'مسح قائمة المشاريع الأخيرة';

  @override
  String get recentListClearedProjectFilesKept =>
      'تم مسح القائمة مع الاحتفاظ بملفات المشاريع.';

  @override
  String get removedRecentsProjectFileKept =>
      'تمت الإزالة من القائمة مع الاحتفاظ بملف المشروع.';

  @override
  String get couldNotUpdateRecentProjectsPleaseTryAgain =>
      'تعذر تحديث قائمة المشاريع الأخيرة. حاول مجددًا.';

  @override
  String get couldNotOpenProjectLocationFileMayHaveMovedInaccessible =>
      'تعذر فتح مكان المشروع. ربما نُقل الملف أو تعذر الوصول إليه.';

  @override
  String get noRecentProjectsOpenProjectAddItHere =>
      'لا توجد مشاريع أخيرة. افتح مشروعًا لإضافته هنا.';

  @override
  String get localProjectSnapshot => 'نسخة محلية للمشروع';

  @override
  String get dragReorder => 'اسحب لتغيير الترتيب';

  @override
  String get projectActions => 'خيارات المشروع';

  @override
  String get showFinder => 'إظهار في Finder';

  @override
  String get copyFilePath => 'نسخ مسار الملف';

  @override
  String get moveUp => 'نقل لأعلى';

  @override
  String get moveDown => 'نقل لأسفل';

  @override
  String get removeRecents => 'إزالة من القائمة';

  @override
  String get prepareAddApprovedScenes => 'تجهيز وإضافة المشاهد المعتمدة';

  @override
  String get advancedAdjustments => 'تعديلات متقدمة';

  @override
  String get separatingElements => 'فصل العناصر';

  @override
  String get convertingElementsSvg => 'تحويل العناصر إلى SVG';

  @override
  String get stopPreparation => 'إيقاف التجهيز';

  @override
  String
  get automaticallySeparateElementsConvertThemSvgCompletedWorkReusedWhenYouContinue =>
      'فصل العناصر وتحويلها إلى SVG تلقائيًا. عند الاستكمال يُستخدم العمل المكتمل دون إعادته.';

  @override
  String
  get preparationStoppedCompletedElementsSavedContinueFinishRemainingScenes =>
      'تم إيقاف التجهيز وحفظ العناصر المكتملة؛ يمكنك الاستكمال لتجهيز باقي المشاهد.';

  @override
  String get addAsSvgPenDrawing => 'إضافة كـ SVG للرسم بالقلم';

  @override
  String get processing => 'جارٍ التجهيز…';

  @override
  String
  get svgConversionCouldNotFinishSavedImagesCompletedSvgElementsPreservedRetry =>
      'تعذر إكمال تحويل SVG. الصور والعناصر المكتملة محفوظة. أعد المحاولة أو قسّم الصور الكبيرة لمناطق أصغر.';

  @override
  String
  get noChatGptModelReadyReturnScriptStudioRefreshConnectionSelectModel =>
      'لم يكتمل تحديد موديل ChatGPT. ارجع لاستوديو الاسكريبت وحدّث الاتصال واختر موديلًا. الرسومات المحفوظة لم تتغير.';

  @override
  String
  get couldNotCompleteStepSavedArtworkUnchangedCheckChatGptConnectionImage =>
      'تعذر إكمال الخطوة. الرسومات المحفوظة لم تتغير. راجع اتصال ChatGPT وإتاحة توليد الصور.';

  @override
  String get customLayout => 'توزيع مخصص';

  @override
  String get centralIdeaBranches => 'فكرة مركزية وفروع';

  @override
  String get sequentialSteps => 'خطوات متتابعة';

  @override
  String get twoColumnComparison => 'مقارنة بعمودين';

  @override
  String get layoutUpdatedLocallyReviewPreviewBeforeApproval =>
      'تم تغيير التوزيع محليًا دون توكنز. راجع المعاينة قبل الاعتماد.';

  @override
  String get builtIllustration => 'رسمة جاهزة مدمجة';

  @override
  String get compositionReview => 'مراجعة تكوين اللوحة';

  @override
  String
  get checkFocalIdeaReadableCaptionsMeaningfulConnectionsBeforeApproval =>
      'راجع وضوح الفكرة الأساسية والنصوص وترابط العناصر قبل الاعتماد.';

  @override
  String get improveComposition => 'تحسين تكوين هذا المشهد';

  @override
  String get reviewHowDrawingsRelateNoConnectionsDefined =>
      'راجع علاقة الرسومات ببعضها؛ لم تُحدد وصلات بينها.';

  @override
  String get headingMayDominateBoard =>
      'العنوان كبير وقد يطغى على محتوى اللوحة.';

  @override
  String get someDrawingsMayTooSmallRead =>
      'بعض الرسومات قد تكون أصغر من أن تظهر بوضوح.';

  @override
  String get someElementsOverlapCheckOverlapIntentional =>
      'بعض العناصر متداخلة؛ راجع أن التداخل مقصود.';

  @override
  String get choosingFontHereAppliesItWholeText =>
      'اختيار خط من هنا يطبّقه على النص بالكامل.';

  @override
  String get arabicFont => 'الخط العربي';

  @override
  String get englishFont => 'الخط الإنجليزي';

  @override
  String get oneFontBothLanguages => 'خط واحد للغتين';

  @override
  String get separateArabicEnglishFonts => 'خط مستقل لكل لغة';

  @override
  String get mixedTextUsesEachLanguageFontWithinSameEditableText =>
      'الجملة المختلطة تستخدم خط كل لغة داخل نفس النص القابل للتعديل.';

  @override
  String get automaticByTextLanguage => 'تلقائي حسب لغة النص';

  @override
  String get textDrawingStyle => 'الخطوط وأسلوب الرسم';

  @override
  String get titleFont => 'خط العناوين';

  @override
  String get bodyFont => 'خط النصوص';

  @override
  String get classicLineArt => 'رسم خطي كلاسيكي';

  @override
  String get coloredSketchnote => 'سكيتش نوت ملوّن';

  @override
  String get fontsAffectEditableTextOnlyDrawingsKeepTheirOwnShapesColors =>
      'الخطوط تخص النصوص والعناوين القابلة للتعديل فقط. الرسومات تحتفظ بأشكالها وألوانها.';

  @override
  String
  get cleanBoardConnectedVisualIdeasDarkInkRestrainedPastelFillsReviewEvery =>
      'لوحة نظيفة وأفكار بصرية مترابطة وخطوط داكنة وتعبئات لونية هادئة. راجع كل مشهد قبل الاعتماد.';

  @override
  String get newDrawingStyleAppliesWhenYouPlanAgainExistingDrawingsKept =>
      'نمط الرسم الجديد يُطبّق عند إعادة التخطيط. الرسومات الحالية محفوظة.';

  @override
  String get designSettingsSavedFontChangesDoNotUseAiTokens =>
      'تم حفظ إعدادات التصميم. تغيير الخطوط لا يستهلك توكنز ذكاء اصطناعي.';

  @override
  String get coloredSketchnoteEditableTextSvgColorsAppearOnCompletion =>
      'سكيتش نوت ملوّن · نصوص وSVG قابلة للتعديل · تظهر الألوان عند اكتمال الرسم';

  @override
  String get drawingRejectedInvalidSvgPathSyntaxSavedDrawingsUnchanged =>
      'تم رفض الرسمة: صيغة مسار SVG غير صحيحة. الرسومات المحفوظة لم تتغير.';

  @override
  String get drawingRejectedPathEmptyOutsideDrawingAreaSavedDrawingsUnchanged =>
      'تم رفض الرسمة: يوجد مسار فارغ أو خارج مساحة الرسم. الرسومات المحفوظة لم تتغير.';

  @override
  String
  get drawingRejectedUnsupportedColorUseRrggbbNoneSavedDrawingsUnchanged =>
      'تم رفض الرسمة: لون غير مدعوم؛ الصيغة المطلوبة #RRGGBB أو none. الرسومات المحفوظة لم تتغير.';

  @override
  String get drawingRejectedPathHasNeitherStrokeNorFillSavedDrawingsUnchanged =>
      'تم رفض الرسمة: يوجد مسار بدون خط أو تعبئة. الرسومات المحفوظة لم تتغير.';

  @override
  String get drawingRejectedNoDrawableStrokesSavedDrawingsUnchanged =>
      'تم رفض الرسمة: لا توجد مسارات قابلة للرسم. الرسومات المحفوظة لم تتغير.';

  @override
  String get drawingRejectedTooMuchVectorDataSavedDrawingsUnchanged =>
      'تم رفض الرسمة: حجم بيانات الرسم أكبر من المسموح. الرسومات المحفوظة لم تتغير.';

  @override
  String get drawingRejectedUnsupportedSvgFeaturesSavedDrawingsUnchanged =>
      'تم رفض الرسمة: تحتوي على خصائص SVG غير مدعومة. الرسومات المحفوظة لم تتغير.';

  @override
  String signedAs(Object account) {
    return 'تم تسجيل الدخول بحساب $account';
  }

  @override
  String plan(Object plan) {
    return 'الباقة: $plan';
  }

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get model => 'الموديل';

  @override
  String get reasoningEffort => 'مستوى التفكير';

  @override
  String get signedSuccessfully => 'تم تسجيل الدخول بنجاح.';

  @override
  String get signFailedPleaseTryAgain =>
      'لم يكتمل تسجيل الدخول. حاول مرة أخرى.';

  @override
  String get finishSigningBrowserPageUpdatesAutomatically =>
      'أكمل تسجيل الدخول في المتصفح. ستتحدث هذه الصفحة تلقائيًا.';

  @override
  String get signedOutSavedWorkStillAvailable =>
      'تم تسجيل الخروج. ما زال عملك المحفوظ متاحًا.';

  @override
  String get couldNotSaveModelPreferencesCurrentSelectionStillWorks =>
      'تعذر حفظ تفضيلات الموديل. اختيارك الحالي ما زال يعمل.';

  @override
  String get effortNone => 'بدون تفكير إضافي';

  @override
  String get effortMinimal => 'أدنى';

  @override
  String get effortLow => 'منخفض';

  @override
  String get effortMedium => 'متوسط';

  @override
  String get effortHigh => 'مرتفع';

  @override
  String get effortXhigh => 'مرتفع جدًا';

  @override
  String get effortMax => 'أقصى';

  @override
  String get effortUltra => 'فائق';

  @override
  String get scriptStudio => 'استوديو الاسكريبت';

  @override
  String get script => 'الاسكريبت';

  @override
  String get scenesPreview => 'المشاهد والمعاينة';

  @override
  String get approvedLibrary => 'المكتبة المعتمدة';

  @override
  String get connectCodex => 'ربط Codex';

  @override
  String get refreshConnection => 'تحديث الاتصال';

  @override
  String get signChatGpt => 'تسجيل الدخول بحساب ChatGPT';

  @override
  String tokensSessionOut(Object input, Object output) {
    return 'توكنز هذه الجلسة: $input إدخال / $output إخراج';
  }

  @override
  String get stop => 'إيقاف';

  @override
  String get retryLoadingDrafts => 'إعادة تحميل المسودات';

  @override
  String get planFirstReuseApprovedDrawingsThenGenerateOnlyWhatMissing =>
      'خطّط أولًا، وأعد استخدام الرسومات المعتمدة، ثم أنشئ العناصر الناقصة فقط.';

  @override
  String
  get codexReceivesScriptBriefMatchingLibraryDescriptionsWhenYouGenerateUsesChat =>
      'عند التوليد، يستقبل Codex الاسكريبت والتوجيهات وأوصاف العناصر المناسبة من المكتبة. يستخدم حدود حساب ChatGPT دون مفتاح API.';

  @override
  String get videoScript => 'اسكريبت الفيديو';

  @override
  String get audienceStyleRecurringCharacters =>
      'الجمهور والأسلوب والشخصيات المتكررة';

  @override
  String
  get whiteboardClassicEditableSvgDrawingsOriginalColorsAppearOnCompletion =>
      'وايت بورد كلاسيكي · رسومات SVG قابلة للتعديل · تظهر الألوان الأصلية عند الاكتمال';

  @override
  String get planScenes => 'تخطيط المشاهد';

  @override
  String get startScriptPlanScenes => 'ابدأ بإدخال الاسكريبت لتخطيط المشاهد.';

  @override
  String get sceneHasMissingDrawingsGenerateThemChooseApprovedLibraryAssets =>
      'توجد رسومات ناقصة في هذا المشهد. أنشئها أو اختر عناصر معتمدة من المكتبة.';

  @override
  String get generateMissingDrawings => 'إنشاء الرسومات الناقصة';

  @override
  String get approveSceneSaveDrawings => 'اعتماد المشهد وحفظ الرسومات';

  @override
  String get approved => 'معتمد';

  @override
  String get editableText => 'نص قابل للتعديل';

  @override
  String get reusedLibrary => 'مستخدم من المكتبة';

  @override
  String get draftDrawing => 'رسم مسودة';

  @override
  String get newDrawingNeeded => 'يحتاج رسمًا جديدًا';

  @override
  String get describeChangeScene => 'صف تعديلًا لهذا المشهد';

  @override
  String get reviseSceneOnly => 'تعديل هذا المشهد فقط';

  @override
  String get searchNamesCategoriesTags =>
      'البحث بالأسماء والتصنيفات والكلمات المفتاحية';

  @override
  String get openLibraryFolder => 'فتح فولدر المكتبة';

  @override
  String get noApprovedDrawingsYet => 'لا توجد رسومات معتمدة بعد.';

  @override
  String approvedSceneCount(Object count) {
    return 'المشاهد المعتمدة: $count';
  }

  @override
  String get addApprovedScenesProject => 'إضافة المشاهد المعتمدة للمشروع';

  @override
  String get chooseApprovedDrawing => 'اختيار رسم معتمد';

  @override
  String get replaceDraftPlan => 'استبدال خطة المسودة؟';

  @override
  String
  get newPlanReplacesDraftScenesAfterSuccessfulGenerationApprovedLibraryDrawingsProject =>
      'تستبدل الخطة الجديدة مشاهد المسودة بعد نجاح التوليد. تبقى رسومات المكتبة المعتمدة ومشروعك محفوظة.';

  @override
  String get createNewPlan => 'إنشاء خطة جديدة';

  @override
  String
  get automaticAttentionReviewCompleteSendSpecificFollowUpReconsiderCameraMotion =>
      'اكتملت مراجعة توجيه الانتباه التلقائية. أرسل طلبًا محددًا جديدًا لمراجعة حركة الكاميرا.';

  @override
  String
  get keptExistingSemanticRevealEmphasisNoAdditionalCameraMovementNeeded =>
      'تم الاحتفاظ بالظهور والتأكيد الدلالي الموجودين دون إضافة حركة كاميرا.';

  @override
  String get visualAttentionReviewUnavailableCompleteBoardKept =>
      'تعذرت المراجعة البصرية لتوجيه الانتباه؛ تم الاحتفاظ باللوحة كاملة.';

  @override
  String
  get independentContextBoundariesWereNotVerifiedCompleteBoardKeptInsteadAcceptingCrop =>
      'لم تُتحقق حدود مستقلة للسياق؛ تم الاحتفاظ باللوحة كاملة بدل قبول قصّها.';

  @override
  String
  get optionalAttentionReviewDidNotApproveSafeCameraChangeCompleteBoardKept =>
      'لم توافق مراجعة توجيه الانتباه الاختيارية على تغيير آمن للكاميرا؛ تم الاحتفاظ باللوحة كاملة.';

  @override
  String get reviewingAttentionWithoutUnnecessaryCameraMovement =>
      'جارٍ مراجعة توجيه الانتباه دون حركة كاميرا غير ضرورية…';

  @override
  String get readingCurrentSceneSpeech =>
      'جارٍ قراءة توقيت كلام المشهد الحالي…';

  @override
  String get cameraFocusCannotReplaceManualCameraMoves =>
      'لا يمكن لتركيز الكاميرا استبدال حركات الكاميرا اليدوية.';

  @override
  String get invalidCameraFocusRequest => 'طلب تركيز الكاميرا غير صالح.';

  @override
  String get readCurrentSceneSpeechBeforeFocusingCamera =>
      'راجع توقيت صوت المشهد ولقطة منه قبل تركيز الكاميرا.';

  @override
  String get invalidCameraFocusTarget => 'منطقة تركيز الكاميرا غير صالحة.';

  @override
  String get focusTargetAlreadyFillsView => 'منطقة التركيز تملأ العرض بالفعل.';

  @override
  String get phraseHasNoQuietCameraWindowAfterTargetAppears =>
      'لا تتيح هذه العبارة وقتًا هادئًا للكاميرا بعد اكتمال ظهور العنصر.';

  @override
  String get couldNotPreviewSceneTryRevisingDrawings =>
      'تعذّرت معاينة المشهد. جرّب تعديل رسوماته.';

  @override
  String get pausePreview => 'إيقاف المعاينة مؤقتًا';

  @override
  String get previewDrawing => 'معاينة الرسم';

  @override
  String get installCodexOnDeviceThenReconnect =>
      'ثبّت Codex على الجهاز ثم أعد الاتصال.';

  @override
  String get signChatGptThenRefreshConnection =>
      'سجّل دخول ChatGPT ثم حدّث الاتصال.';

  @override
  String get couldNotVerifyAccountLimitsTryReconnecting =>
      'تعذّر التحقق من حدود الحساب. أعد الاتصال.';

  @override
  String get codexLimitReachedSavedWorkStillAvailable =>
      'وصلت إلى حد استخدام Codex. عملك المحفوظ ما زال متاحًا.';

  @override
  String get couldNotOpenSignTryAgain =>
      'تعذّر فتح تسجيل الدخول. حاول مرة أخرى.';

  @override
  String get connectionLostSavedDraftsAvailableReconnectContinue =>
      'انقطع الاتصال. المسودات محفوظة؛ أعد الاتصال للاستكمال.';

  @override
  String get stoppedCompletedDraftsSaved =>
      'تم الإيقاف. المسودات المكتملة محفوظة.';

  @override
  String get generatedResultInvalidPreviousDraftUnchanged =>
      'نتيجة التوليد غير صالحة. لم تتغير المسودة السابقة.';

  @override
  String get couldNotCompleteStepSavedWorkUnchangedTryAgain =>
      'تعذّر إتمام الخطوة. عملك المحفوظ لم يتغير. حاول مرة أخرى.';

  @override
  String get connectedCodex => 'تم الاتصال بـCodex.';

  @override
  String get finishSigningBrowserThenRefreshConnection =>
      'أكمل تسجيل الدخول في المتصفح ثم حدّث الاتصال.';

  @override
  String get usingSavedPlanNoAiRequestNeeded =>
      'استخدام الخطة المحفوظة دون طلب جديد للذكاء الاصطناعي.';

  @override
  String get planSavedReviewScenesThenGenerateMissingDrawings =>
      'تم حفظ الخطة. راجع المشاهد ثم أنشئ الرسومات الناقصة.';

  @override
  String get generatingMissingDrawings => 'جارٍ إنشاء الرسومات الناقصة…';

  @override
  String get previewReadyCheckDrawingAnimationBeforeApproval =>
      'المعاينة جاهزة. راجع حركة الرسم قبل الاعتماد.';

  @override
  String get sceneApprovedDrawingsSavedReuse =>
      'تم اعتماد المشهد وحفظ رسوماته لإعادة الاستخدام.';

  @override
  String get people => 'أشخاص';

  @override
  String get technology => 'تقنية';

  @override
  String get education => 'تعليم';

  @override
  String get business => 'أعمال';

  @override
  String get objects => 'أشياء';

  @override
  String get symbols => 'رموز';

  @override
  String get nature => 'طبيعة';

  @override
  String get health => 'صحة';

  @override
  String get redrawElement => 'إعادة رسم هذا العنصر';

  @override
  String get describeDrawingChange => 'صف التغيير المطلوب في الرسم';

  @override
  String get generateRevisedDrawing => 'إنشاء الرسم المعدّل';

  @override
  String get svgDrawingGuide => 'دليل رسم SVG';

  @override
  String get cleanPathsMakeBetterPenAnimation =>
      'المسارات النظيفة تعطي حركة قلم أفضل.';

  @override
  String get howColorsAppear => 'كيف تظهر الألوان';

  @override
  String
  get duringDrawingMbsketchFollowsPathsUsingPenColorWidthProjectSettingsOriginal =>
      'أثناء الرسم، يتتبّع MBSketch المسارات بلون القلم وسُمكه من إعدادات المشروع. تظهر ألوان SVG الأصلية عند اكتمال العنصر. ملف SVG وحده لا يضيف تلوينًا تدريجيًا باليد.';

  @override
  String get trueVectorArtwork => 'رسومات متجهة حقيقية';

  @override
  String get usePathsVectorShapesNotEmbeddedPngJpgImagesRenamingImageSvg =>
      'استخدم المسارات والأشكال المتجهة، وليس صور PNG أو JPG مضمّنة. تغيير امتداد الصورة إلى SVG لا ينشئ مسارات قابلة للرسم.';

  @override
  String get onePathPerPenStroke => 'مسار لكل ضربة قلم';

  @override
  String get keepLineArtAsCenterlinePathsStrokeFillNoneWhereNoFill =>
      'احتفظ بالخطوط كمسارات وسطية باستخدام stroke وfill=\"none\" عند عدم الحاجة للتعبئة. لا تحوّل سُمك الضربة إلى حدود ممتلئة؛ فقد يتتبّع القلم الحافتين بدل رسم ضربة واحدة. راجع هذه المشكلة في الصور المحوّلة تلقائيًا إلى مسارات.';

  @override
  String get orderDirection => 'الترتيب والاتجاه';

  @override
  String
  get arrangeSvgElementsIntendedDrawingOrderWhilePreservingVisualStackingChooseEach =>
      'رتّب عناصر SVG حسب تسلسل الرسم المطلوب مع الحفاظ على تراكب الأشكال. حدّد بداية كل مسار واتجاهه، وافصل الضربات التي تحتاج رفع القلم. أسماء الطبقات وحدها لا تتحكم في الحركة.';

  @override
  String get smoothEfficientCurves => 'منحنيات سلسة وخفيفة';

  @override
  String
  get useSmoothCurvesOnlyEnoughPointsPreserveShapeRemoveDuplicatePathsStray =>
      'استخدم منحنيات سلسة بعدد نقاط يكفي للحفاظ على الشكل. احذف المسارات المكررة والنقاط الزائدة والأجزاء الصغيرة غير المقصودة. لا يوجد عدد نقاط أو حجم ملف واحد يضمن الجودة.';

  @override
  String get cleanColorRegions => 'مناطق تلوين سليمة';

  @override
  String get closeIntendedColorRegionsSetFillFillRulePreserveHolesPreferFlat =>
      'أغلق مناطق التلوين المقصودة وحدّد fill وfill-rule للحفاظ على الفراغات. فضّل الألوان المسطحة لنتائج أكثر قابلية للتوقع. تجنّب تكرار الحدود المشتركة حتى لا يعيد القلم تتبّعها.';

  @override
  String get canvasMargins => 'مساحة الرسم والهوامش';

  @override
  String
  get provideValidViewBoxPositiveProportionalDimensionsLeaveRoomStrokeEdgesWithout =>
      'حدّد viewBox صحيحًا وأبعادًا موجبة ومتناسقة. اترك مساحة لأطراف الخطوط دون هوامش فارغة كبيرة، وفضّل الإحداثيات الرقمية. viewBox بمقاس 1000 × 1000 يحدّد الإحداثيات وليس دقة الصورة.';

  @override
  String get simpleSelfContainedSvg => 'ملف SVG بسيط ومستقل';

  @override
  String
  get keepStylesInsideFilePreferExplicitFillStrokeStrokeWidthAvoidExternal =>
      'احتفظ بالتنسيقات داخل الملف، وفضّل تحديد fill وstroke وstroke-width مباشرة. تجنّب الموارد الخارجية والتمويه والظلال والأقنعة والقص المعقّد لأكثر نتائج الرسم استقرارًا. قد تختلف المؤثرات أثناء الحركة عن الشكل المكتمل.';

  @override
  String get textHandwriting => 'النصوص والكتابة اليدوية';

  @override
  String
  get convertTextPathsPreserveAppearanceWithoutInstalledFontsRetainingArabicShapingJoined =>
      'حوّل النصوص إلى مسارات لتثبيت مظهرها دون خطوط مُثبّتة، مع الحفاظ على تشكيل العربية واتصال حروفها. حدود الخط الطباعي ليست كتابة يدوية؛ الكتابة الطبيعية تحتاج مسارات ضربات الحروف بترتيب كتابتها.';

  @override
  String get previewAtFinalSize => 'المعاينة بالحجم النهائي';

  @override
  String
  get checkBothAnimationFinishedArtworkAtIntendedSizeZoomAdjustPenWidth =>
      'راجع الحركة والرسم المكتمل عند حجم العرض والتكبير المطلوبين، واضبط سُمك القلم داخل البرنامج. مسارات SVG لا تحتاج إعداد 300 DPI؛ وتتأثر حدة الفيديو أيضًا بدقة التصدير والضغط.';

  @override
  String get copyGuide => 'نسخ الدليل';

  @override
  String get copyAiPrompt => 'نسخ طلب للذكاء الاصطناعي';

  @override
  String get copiedClipboard => 'تم النسخ إلى الحافظة';

  @override
  String get couldNotCopySelectTextCopyItManually =>
      'تعذّر النسخ. حدّد النص وانسخه يدويًا.';

  @override
  String
  get createCompleteValidSvgDescribeDrawingPrepareItSequentialPenDrawingMbsketch =>
      'أنشئ ملف SVG صالحًا ومكتملًا للرسم التالي: [اكتب وصف الرسم]. جهّزه للرسم المتتابع بالقلم داخل MBSketch وفق المتطلبات التالية. لا تضف مسارات توجيه خفية أو مكررة. سلّم ملف SVG.';

  @override
  String get holdAfterDrawingS => 'تثبيت المشهد بعد الرسم (ث)';

  @override
  String get keepCompletedSceneVisibleWhileNarrationContinues0AddsNoExtraTime =>
      'يظل المشهد مكتملًا بعد انتهاء الرسم وحركة الكاميرا بينما يستمر الشرح. صفر لا يضيف وقتًا.';

  @override
  String get graphitePencil => 'رصاص جرافيت';

  @override
  String get disableSnapping => 'إيقاف الالتقاط الذكي';

  @override
  String get enableSnapping => 'تشغيل الالتقاط الذكي';

  @override
  String get rotation => 'الدوران (°)';

  @override
  String get previewSoundThenSelectIt =>
      'استمع للصوت، ثم اضغط على بطاقته لاختياره.';

  @override
  String get value12SecondsWritingSound => 'حوالي 12 ثانية · صوت كتابة';

  @override
  String get stopPreview => 'إيقاف المعاينة';

  @override
  String get previewSound => 'معاينة الصوت';

  @override
  String get unablePreviewAudio => 'تعذّر تشغيل معاينة الصوت.';

  @override
  String get pencilOnPaper => 'قلم رصاص على الورق';

  @override
  String get softWriting => 'كتابة هادئة';

  @override
  String get chooseAudioFile => 'اختيار ملف صوت';

  @override
  String get onlyWhileDrawing => 'أثناء الرسم فقط';

  @override
  String get finePen => 'قلم رفيع';

  @override
  String get frontMarker => 'ماركر أمامي';

  @override
  String get writingMarker => 'ماركر للكتابة';

  @override
  String get blueMarker => 'ماركر أزرق';

  @override
  String get darkSkinMarker => 'ماركر ببشرة داكنة';

  @override
  String get technicalPen => 'قلم هندسي';

  @override
  String get wheatSkinBlackPencil => 'يد قمحية · رصاص أسود';

  @override
  String get wheatSkinBlackFineliner => 'يد قمحية · فلوماستر أسود';

  @override
  String get wheatSkinInkPen => 'يد قمحية · قلم حبر';

  @override
  String get loadMoreGraphics => 'عرض المزيد من الرسومات';

  @override
  String get libraryCleanup => 'تنظيف المكتبة';

  @override
  String get scanClean => 'فحص وتنظيف';

  @override
  String get noInvalidGraphicsFound => 'لم يتم العثور على رسومات تالفة.';

  @override
  String removedInvalidGraphics(Object count) {
    return 'تم حذف $count من الرسومات التالفة.';
  }

  @override
  String get close => 'إغلاق';

  @override
  String get svgImportResults => 'نتائج استيراد SVG';

  @override
  String importedGraphics(Object count) {
    return 'تم استيراد $count من الرسومات.';
  }

  @override
  String get couldNotImportFiles => 'تعذر استيراد الملفات التالية:';

  @override
  String get previewGraphicsBeforeExporting =>
      'عاين الرسومات التالية قبل التصدير:';

  @override
  String get manageLibrary => 'إدارة المكتبة';

  @override
  String get libraryChangesDoNotRemoveGraphicsAlreadyPlacedScenes =>
      'تعديلات المكتبة لا تحذف الرسومات الموجودة بالفعل داخل المشاهد.';

  @override
  String get noSavedGraphicsFound => 'لا توجد رسومات محفوظة مطابقة.';

  @override
  String get unableUpdateLibraryPleaseTryAgain =>
      'تعذر تحديث المكتبة. حاول مرة أخرى.';

  @override
  String get svgImportedOriginalMarginsProtectStrokeEdges =>
      'تم استيراد SVG مع الاحتفاظ بهوامشه الأصلية لحماية أطراف الرسم.';

  @override
  String
  get svgImportedSomeEffectsMayLookDifferentDuringDrawingPreviewAnimationBefore =>
      'تم استيراد SVG. قد تختلف بعض التأثيرات أثناء الرسم؛ عاين الحركة قبل التصدير.';

  @override
  String get previewHands => 'معاينة الأيدي';

  @override
  String get chooseDrawingHand => 'اختر يد الرسم';

  @override
  String get importPngProjectSettings => 'استورد صورة PNG من إعدادات المشروع';

  @override
  String get unlockLayer => 'فتح قفل الطبقة';

  @override
  String get lockLayer => 'قفل الطبقة';

  @override
  String get hideLayer => 'إخفاء الطبقة';

  @override
  String get showLayer => 'إظهار الطبقة';

  @override
  String get dragReorderLayers => 'اسحب لتغيير ترتيب الطبقات';

  @override
  String get topLayersDrawLastDragHandleReorder =>
      'الطبقات الأعلى تُرسم أخيرًا. اسحب المقبض لتغيير الترتيب.';

  @override
  String get bundledArabicFont => 'خط عربي مدمج';

  @override
  String get arabicTextUsesBundledNotoSansArabicFont =>
      'يُرسم النص العربي باستخدام خط Noto Sans Arabic المدمج.';

  @override
  String get selectedFontMissingCharactersChooseArabicFont =>
      'الخط المختار لا يحتوي على بعض الحروف. اختر خطًا عربيًا.';

  @override
  String get fontFamily => 'عائلة الخط';

  @override
  String get fontStyle => 'نمط الخط';

  @override
  String get regular => 'عادي';

  @override
  String get bold => 'عريض';

  @override
  String get italic => 'مائل';

  @override
  String get boldItalic => 'عريض مائل';

  @override
  String get underline => 'تسطير';

  @override
  String get strikethrough => 'شطب';

  @override
  String get textColor => 'لون النص';

  @override
  String get writeText => 'اكتب النص هنا';

  @override
  String get livePreview => 'معاينة مباشرة';

  @override
  String get writeTextPreviewIt => 'اكتب نصًا لعرض المعاينة';

  @override
  String get sameOutlinesUsedOnCanvasExport =>
      'نفس المسارات المستخدمة على اللوحة وفي التصدير.';

  @override
  String get searchFonts => 'البحث في الخطوط';

  @override
  String get bundledFont => 'خط مدمج مع التطبيق';

  @override
  String get importedFileSuppliesOwnFontFaceChooseBoldItalicFileAnotherStyle =>
      'يختار البرنامج النمط المتاح من عائلة الخط تلقائيًا. لو النمط مش متاح، أضف ملفه إلى مكتبة الخطوط.';

  @override
  String get unableOpenFontFile => 'تعذر فتح ملف الخط.';

  @override
  String get unableSaveFontFile => 'تعذر حفظ ملف الخط داخل البرنامج.';

  @override
  String get importSaveFontTtfOtf => 'استيراد وحفظ خط (TTF / OTF)';

  @override
  String get importSaveFont => 'استيراد وحفظ خط';

  @override
  String get savedFontsStayAvailableMbsketchIfOriginalFileRemoved =>
      'تظل الخطوط المحفوظة متاحة داخل البرنامج حتى بعد حذف الملف الأصلي.';

  @override
  String get savedMbsketch => 'محفوظة داخل البرنامج';

  @override
  String get includedMbsketch => 'مدمجة مع البرنامج';

  @override
  String get deviceFonts => 'خطوط الجهاز';

  @override
  String get availableOffline => 'متاح دون الملف الأصلي';

  @override
  String get saveWhenSelected => 'يُحفظ عند اختياره';

  @override
  String get removeSavedFont => 'إزالة الخط المحفوظ';

  @override
  String get removeSavedFontConfirmation => 'إزالة الخط المحفوظ؟';

  @override
  String get textAlreadyUsingFontKeepsEmbeddedCopy =>
      'النصوص التي تستخدم هذا الخط تحتفظ بنسختها المضمّنة.';

  @override
  String get unableRenderFontChooseAnotherFontFile =>
      'تعذر رسم هذا الخط. اختر ملف خط آخر.';

  @override
  String get chooseFontAdjustStylePreviewActualDrawingBeforeAddingIt =>
      'اختر الخط واضبط نمطه وعاين الرسم الفعلي قبل إضافته.';

  @override
  String get b => 'عريض';

  @override
  String get i => 'مائل';

  @override
  String get u => 'تسطير';

  @override
  String get secondsUnitUppercase => 'شطب';

  @override
  String get character => 'شخصية';

  @override
  String get rectangle => 'مستطيل';

  @override
  String get rectangleRounded => 'مستطيل مستدير';

  @override
  String get square => 'مربع';

  @override
  String get squareRounded => 'مربع مستدير';

  @override
  String get circle => 'دائرة';

  @override
  String get ellipseVertical => 'شكل بيضاوي';

  @override
  String get lineHorizontal => 'خط أفقي';

  @override
  String get triangle => 'مثلث';

  @override
  String get speechBubble => 'فقاعة كلام';

  @override
  String get thoughtBubble => 'فقاعة تفكير';

  @override
  String get crossfadeValueLabel => 'تلاشي';

  @override
  String get wipeValueLabel => 'مسح';

  @override
  String get noneValueLabel => 'بدون';

  @override
  String get secondsUnit => 'ث';

  @override
  String
  get complexScriptShapingNotYetEquivalentWpfImportOutlinedSvgReferenceGeometry =>
      'تشكيل النصوص المركبة لم يطابق WPF بعد. استورد النص كمسارات SVG للحصول على شكله المرجعي.';

  @override
  String
  get relativeImplicitNestedSvgViewportDimensionsNotYetSupportedDuringStrokeDrawing =>
      'أبعاد SVG الداخلية النسبية أو غير المحددة غير مدعومة بعد أثناء الرسم.';

  @override
  String
  get nestedSvgViewportClippingRequiresReferenceValidationViewportBoundsRetained =>
      'قص SVG الداخلي يحتاج إلى مقارنة مرجعية؛ تم الاحتفاظ بحدود اللوحة.';

  @override
  String get svgClipPathNotYetSupportedDuringStrokeDrawing =>
      'قناع قص SVG هذا غير مدعوم بعد أثناء الرسم.';

  @override
  String
  get svgClipMaskFilterRequiresReferenceValidationDuringStrokeDrawingViewportBounds =>
      'قص وأقنعة وفلاتر SVG تحتاج إلى مقارنة أثناء الرسم؛ تم الاحتفاظ بحدود اللوحة.';

  @override
  String
  get percentageSvgGeometryRequiresReferenceValidationViewportBoundsRetained =>
      'أبعاد SVG بالنسبة المئوية تحتاج إلى مقارنة مرجعية؛ تم الاحتفاظ بحدود اللوحة.';

  @override
  String get language => 'اللغة';

  @override
  String get tools => 'أدوات';

  @override
  String get headerActions => 'أوامر الشريط العلوي';

  @override
  String get downloadArabicFonts => 'تحميل خطوط عربية';

  @override
  String
  get fontsSupportArabicEnglishDownloadOnceThenUseOfflineSelectedFontEmbedded =>
      'هذه الخطوط تدعم العربية والإنجليزية. حمّل الخط مرة واحدة واستخدمه دون إنترنت. يُضمّن الخط المختار عند حفظ المشروع.';

  @override
  String get downloadedArabicEnglish => 'محمّل • يدعم العربية والإنجليزية';

  @override
  String get arabicEnglishGoogleFonts => 'العربية والإنجليزية • Google Fonts';

  @override
  String get deviceFontsAlreadyInstalledButMayNotContainArabicLetters =>
      'خطوط الجهاز مثبتة بالفعل، لكنها قد لا تحتوي على حروف عربية.';

  @override
  String get unableLoadFontsTryAgain => 'تعذر تحميل قائمة الخطوط. حاول مجددًا.';

  @override
  String get couldNotDownloadFontCheckConnectionTryAgain =>
      'تعذر تنزيل الخط. تحقق من الإنترنت وحاول مجددًا.';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get appearance => 'المظهر';

  @override
  String get window => 'النافذة';

  @override
  String get selectAll => 'تحديد الكل';

  @override
  String get help => 'المساعدة';

  @override
  String get aboutMbsketch => 'حول MBSketch';

  @override
  String get whatSNew => 'ما الجديد';

  @override
  String get file => 'ملف';

  @override
  String get edit => 'تحرير';

  @override
  String get view => 'عرض';

  @override
  String get light => 'فاتح';

  @override
  String get darkModeValueLabel => 'داكن';

  @override
  String get system => 'النظام';

  @override
  String get referencePalette => 'لوحة الألوان المرجعية';

  @override
  String get classicPalette => 'لوحة الألوان الكلاسيكية';

  @override
  String get appearancePreferenceNotSavedSessionKeepsChoice =>
      'لم يُحفظ اختيار المظهر. سيبقى اختيارك في هذه الجلسة.';

  @override
  String get newProject => 'مشروع جديد';

  @override
  String get openProject => 'فتح مشروع';

  @override
  String get openedCachedCopyUseOpenProjectReconnectOriginalFileSaveNewCopy =>
      'تم فتح النسخة المحلية. استخدم فتح المشروع لربط الملف الأصلي، أو احفظ نسخة جديدة.';

  @override
  String get updateProject => 'تحديث المشروع';

  @override
  String get saveNewCopy => 'حفظ نسخة جديدة';

  @override
  String get savingProjectStatus => 'جارٍ حفظ المشروع…';

  @override
  String get projectUpdated => 'تم تحديث المشروع';

  @override
  String get projectFileChangedOutsideMbsketchReopenItSaveNewCopy =>
      'الملف اتعدل خارج البرنامج. افتحه من جديد أو احفظ نسخة جديدة.';

  @override
  String get couldNotUpdateProjectReopenFileSaveNewCopy =>
      'تعذر تحديث المشروع. افتح الملف من جديد أو احفظ نسخة جديدة.';

  @override
  String get projectSavedButRecentProjectsListCouldNotUpdated =>
      'تم حفظ المشروع، لكن تعذر تحديث قائمة المشاريع الأخيرة.';

  @override
  String get saveProject => 'حفظ المشروع';

  @override
  String get closeProject => 'إغلاق المشروع';

  @override
  String get save => 'حفظ';

  @override
  String get cancel => 'إلغاء';

  @override
  String get done => 'تم';

  @override
  String get apply => 'تطبيق';

  @override
  String get create => 'إنشاء';

  @override
  String get remove => 'إزالة';

  @override
  String get delete => 'حذف';

  @override
  String get discard => 'تجاهل';

  @override
  String get undo => 'تراجع';

  @override
  String get redo => 'إعادة';

  @override
  String
  get elementOutlinesOverlapOnVisiblePixelsReviewIsolateElementBeforeConvertingShared =>
      'حدود العناصر متداخلة على أجزاء ظاهرة من الرسم. راجع «عزل العنصر» قبل التحويل؛ يجب أن ينتمي كل جزء لعنصر واحد فقط.';

  @override
  String get isolateElement => 'عزل العنصر';

  @override
  String get previewIsolatedElement => 'معاينة العنصر منفردًا';

  @override
  String
  get outlineOnlyElementCloseEachOutlineThenAddSeparateOutlinesDisconnectedDetails =>
      'حدد حدود العنصر فقط بالنقر حوله، ثم أغلق المسار. أضف مسارات مستقلة للأجزاء المنفصلة مثل دوائر التفكير، واستبعد الرسومات المجاورة. تُحفظ البكسلات الأصلية داخل الحدود.';

  @override
  String get closeOutline => 'إغلاق المسار';

  @override
  String get undoOutline => 'تراجع عن التحديد';

  @override
  String get redrawOutlines => 'إعادة تحديد الحدود';

  @override
  String get applyIsolation => 'تطبيق العزل';

  @override
  String get clearPrompt => 'مسح البرمبت';

  @override
  String get undoClear => 'تراجع عن المسح';

  @override
  String get clearsPromptUnapprovedScenesKeepsReferenceApprovedArtwork =>
      'يمسح البرمبت والمشاهد غير المعتمدة، ويحتفظ بالمرجع والرسومات المعتمدة.';

  @override
  String get promptClearedVisualReferenceApprovedArtworkKept =>
      'تم مسح البرمبت مع الاحتفاظ بالمرجع البصري والرسومات المعتمدة.';

  @override
  String get couldNotClearDraftSavedArtworkUnchanged =>
      'تعذر مسح المسودة. الرسومات المحفوظة لم تتغير.';

  @override
  String get copy => 'نسخ';

  @override
  String get cut => 'قص';

  @override
  String get paste => 'لصق';

  @override
  String get duplicate => 'تكرار';

  @override
  String get group => 'تجميع';

  @override
  String get saveImageDevice => 'حفظ الصورة على الجهاز';

  @override
  String get selectImageFirst => 'حدد صورة أولًا';

  @override
  String get imageSaved => 'تم حفظ الصورة';

  @override
  String get couldNotSaveImage => 'تعذر حفظ الصورة';

  @override
  String get ungroup => 'فك التجميع';

  @override
  String get copyGraphic => 'نسخ الرسم';

  @override
  String get cutGraphic => 'قص الرسم';

  @override
  String get pasteGraphic => 'لصق الرسم';

  @override
  String get createNextWhiteboardAnimation =>
      'أنشئ فيديو الرسم على السبورة الخاص بك';

  @override
  String get automaticallySavedOnDevice => 'محفوظ تلقائيًا على هذا الجهاز';

  @override
  String get recentProjects => 'المشاريع الأخيرة';

  @override
  String recover(Object title) {
    return 'استعادة $title';
  }

  @override
  String sceneCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مشهد',
      many: '$count مشهدًا',
      few: '$count مشاهد',
      two: 'مشهدان',
      one: 'مشهد واحد',
      zero: 'لا توجد مشاهد',
    );
    return '$_temp0';
  }

  @override
  String get libraryLabel => 'المكتبة';

  @override
  String get searchLibrary => 'البحث في المكتبة';

  @override
  String get shapes => 'أشكال';

  @override
  String get graphics => 'رسومات';

  @override
  String get text => 'نص';

  @override
  String get templates => 'قوالب';

  @override
  String get addText => 'إضافة نص';

  @override
  String get importSvg => 'استيراد SVG';

  @override
  String get characterSpeaking => 'شخصية تتحدث';

  @override
  String get characterThinking => 'شخصية تفكر';

  @override
  String get characterCaption => 'شخصية مع تعليق';

  @override
  String get titleIntro => 'مقدمة بعنوان';

  @override
  String get dartLearningAsyncGenerators =>
      'تعليم Dart: المولدات غير المتزامنة';

  @override
  String get action => 'الأدوات';

  @override
  String get actions => 'الأدوات';

  @override
  String get preview => 'معاينة';

  @override
  String get exportLabel => 'تصدير';

  @override
  String get layers => 'الطبقات';

  @override
  String get sceneSettings => 'إعدادات المشهد';

  @override
  String get projectSettings => 'إعدادات المشروع';

  @override
  String get editText => 'تحرير النص';

  @override
  String get delayS => 'التأخير (ث)';

  @override
  String get durationS => 'المدة (ث)';

  @override
  String get width => 'العرض';

  @override
  String get height => 'الارتفاع';

  @override
  String get fontSize => 'حجم الخط';

  @override
  String get strokeWidth => 'سُمك القلم';

  @override
  String get x => 'X';

  @override
  String get y => 'Y';

  @override
  String get board => 'السبورة';

  @override
  String get whiteBoard => 'سبورة بيضاء';

  @override
  String get blackboard => 'سبورة سوداء';

  @override
  String get greenboard => 'سبورة خضراء';

  @override
  String get projectTitle => 'عنوان المشروع';

  @override
  String get canvasBackground => 'خلفية اللوحة';

  @override
  String get audioTrim => 'قص المقطع';

  @override
  String get trimEndSeconds => 'نهاية القص (ثوانٍ)';

  @override
  String get use0PlayEndAudio => 'استخدم 0 للتشغيل حتى نهاية الملف الصوتي.';

  @override
  String get audioTrimEndMustFollowStart =>
      'أدخل بداية غير سالبة ونهاية بعدها، أو 0 حتى نهاية الملف.';

  @override
  String get audioVolume => 'مستوى الصوت';

  @override
  String get removeAudio => 'إزالة المقطع الصوتي';

  @override
  String get cameraVoice => 'الكاميرا والتعليق الصوتي';

  @override
  String get formatDrawing => 'المقاس والرسم';

  @override
  String get transitionsAudio => 'الانتقالات والصوت';

  @override
  String get decreaseStrokeWidth => 'تقليل سُمك القلم';

  @override
  String get increaseStrokeWidth => 'زيادة سُمك القلم';

  @override
  String get drawingBackground => 'خلفية الرسم';

  @override
  String get white => 'بيضاء';

  @override
  String get black => 'سوداء';

  @override
  String get green => 'خضراء';

  @override
  String get defaultBoard => 'الوضع الافتراضي';

  @override
  String get transparent => 'شفافة';

  @override
  String get solidColor => 'لون ثابت';

  @override
  String get notebook => 'دفتر مسطر';

  @override
  String get graphPaper => 'ورق مربعات';

  @override
  String get cream => 'كريمية';

  @override
  String get chalkboard => 'سبورة طباشير';

  @override
  String get softGradient => 'تدرّج هادئ';

  @override
  String get warmWhite => 'أبيض دافئ';

  @override
  String get blueprint => 'مخطط أزرق';

  @override
  String get kraft => 'ورق كرافت';

  @override
  String get darkModeLabel => 'داكنة';

  @override
  String get linen => 'نسيج كتاني';

  @override
  String get brandedPaper => 'ورق الهوية';

  @override
  String get softPaper => 'ورق هادئ';

  @override
  String get showMyLogoSnapshots => 'إظهار شعاري في اللقطات المحفوظة';

  @override
  String get appliesSavedSnapshotsOnlyVideosDoNotIncludePersonalLogo =>
      'يُطبق على اللقطات المحفوظة فقط. الفيديوهات لا تحتوي على شعار شخصي.';

  @override
  String get bottomRight => 'أسفل اليمين';

  @override
  String get bottomLeft => 'أسفل اليسار';

  @override
  String get topRight => 'أعلى اليمين';

  @override
  String get topLeft => 'أعلى اليسار';

  @override
  String get paperFillsCanvasArtworkKeepsOriginalColors =>
      'الورقة تملأ مساحة الرسم. العناصر تحتفظ بألوانها الأصلية.';

  @override
  String get checkerboardPreviewGuideOnlyExportProRes4444MovFinalCutPng =>
      'المربعات دليل للمعاينة فقط. اختر MOV بترميز ProRes 4444 لاستخدامه في Final Cut، أو إطارات PNG للاحتفاظ بالشفافية. صيغة MP4 لا تحفظ الشفافية.';

  @override
  String get aspectRatio => 'نسبة الأبعاد';

  @override
  String get youTube19201080 => 'يوتيوب · ⁦1920 × 1080⁩';

  @override
  String get shortsReelsTikTok10801920 =>
      'شورتس / ريلز / تيك توك · ⁦1080 × 1920⁩';

  @override
  String get square10801080 => 'مربع · ⁦1080 × 1080⁩';

  @override
  String get entranceStyle => 'أسلوب الظهور';

  @override
  String get handDrawn => 'رسم باليد';

  @override
  String get fade => 'ظهور تدريجي';

  @override
  String get pop => 'ظهور متدرج بالحجم';

  @override
  String get handStyle => 'شكل اليد';

  @override
  String get lightSkin => 'بشرة فاتحة';

  @override
  String get darkSkin => 'بشرة داكنة';

  @override
  String get cartoon => 'كرتونية';

  @override
  String get scrapBook => 'قصاصات ورقية';

  @override
  String get noneLabel => 'بدون';

  @override
  String get custom => 'مخصص';

  @override
  String get choosePngHand => 'اختيار صورة يد PNG';

  @override
  String get changePngHand => 'تغيير صورة اليد PNG';

  @override
  String get sceneTransition => 'انتقال المشاهد';

  @override
  String get outgoingTransition => 'الانتقال بعد المشهد';

  @override
  String get crossfadeLabel => 'تلاشي تدريجي';

  @override
  String get wipeLabel => 'مسح';

  @override
  String get inherit => 'اتباع إعداد المشروع';

  @override
  String get transitionDurationS => 'مدة الانتقال (ث)';

  @override
  String get backgroundMusicHeading => 'موسيقى الخلفية';

  @override
  String get sceneVoiceover => 'التعليق الصوتي للمشهد';

  @override
  String get sceneName => 'اسم المشهد';

  @override
  String get addCameraEffect => 'إضافة حركة كاميرا';

  @override
  String get cameraEffect => 'حركة الكاميرا';

  @override
  String cameraTimeRange(Object start, Object end) {
    return 'الكاميرا: $start ث ← $end ث';
  }

  @override
  String get startFrameDragSetFocus =>
      'الإطار الأول · اسحب لتحديد موضع التركيز';

  @override
  String get endFrameDragSetFocus => 'الإطار الأخير · اسحب لتحديد موضع التركيز';

  @override
  String get startTimeS => 'وقت البداية (ث)';

  @override
  String get endTimeS => 'وقت النهاية (ث)';

  @override
  String get startFocusX => 'موضع البداية X';

  @override
  String get startFocusY => 'موضع البداية Y';

  @override
  String get endFocusX => 'موضع النهاية X';

  @override
  String get endFocusY => 'موضع النهاية Y';

  @override
  String get startZoom => 'تكبير البداية';

  @override
  String get endZoom => 'تكبير النهاية';

  @override
  String get easing => 'التسارع';

  @override
  String get linear => 'خطي';

  @override
  String get easeIn => 'تسارع تدريجي';

  @override
  String get easeOut => 'تباطؤ تدريجي';

  @override
  String get easeInOut => 'تسارع وتباطؤ';

  @override
  String get trimStartSeconds => 'بداية القص (ثوانٍ)';

  @override
  String get trimEnd0FullTrack => 'نهاية القص (0 = كامل المقطع)';

  @override
  String volumePercent(Object value) {
    return 'مستوى الصوت $value٪';
  }

  @override
  String get unsavedChanges => 'تغييرات غير محفوظة';

  @override
  String get saveUnsavedChanges => 'حفظ التغييرات غير المحفوظة';

  @override
  String get saveVideoAnnotationDocumentBeforeLeaving =>
      'تحب تحفظ مشروع الشرح على فيديو قبل الخروج؟';

  @override
  String get newEditsStillUnsaved => 'لسه فيه تعديلات جديدة لم تُحفظ.';

  @override
  String get openVideoAnnotationDocument => 'فتح مشروع شرح على فيديو';

  @override
  String get videoDocumentCouldNotOpened => 'تعذّر فتح مشروع الشرح على فيديو.';

  @override
  String get locateOriginalVideo => 'تحديد مكان الفيديو الأصلي';

  @override
  String get locateOriginalVideoContentWillVerifiedBeforeReopening =>
      'حدّد مكان الفيديو الأصلي. هنتحقق من محتواه قبل فتح المشروع.';

  @override
  String get saveVideoDocumentAs => 'حفظ مشروع الشرح على فيديو باسم…';

  @override
  String get videoDocumentCouldNotSavedPreviousFileUnchanged =>
      'تعذّر حفظ مشروع الشرح على فيديو. لم يتغيّر الملف السابق.';

  @override
  String get saveProjectBeforeClosing => 'هل تريد حفظ المشروع قبل الإغلاق؟';

  @override
  String get projectSaved => 'تم حفظ المشروع';

  @override
  String get addGraphicBeforeExporting => 'أضف رسمًا قبل التصدير.';

  @override
  String get exportCancelledStatus => 'تم إلغاء التصدير';

  @override
  String get exportSaved => 'تم حفظ التصدير';

  @override
  String get exportingVideo => 'جارٍ تصدير الفيديو';

  @override
  String get cancelExport => 'إلغاء التصدير';

  @override
  String get mp4VideoH26430Fps => 'فيديو MP4 · H.264 · 30 إطارًا/ث';

  @override
  String get movProRes4444Alpha30Fps =>
      'MOV · ProRes 4444 · شفافية · 30 إطارًا/ث';

  @override
  String get pngFrameSequenceZip30Fps => 'إطارات PNG · ملف ZIP · 30 إطارًا/ث';

  @override
  String
  get transparentBackgroundChooseMovFinalCutPngFramesMp4DoesNotPreserve =>
      'خلفية شفافة: اختر MOV لـFinal Cut أو إطارات PNG. صيغة MP4 لا تحفظ الشفافية.';

  @override
  String get fontImported => 'تم استيراد الخط';

  @override
  String get importOriginalFontTtfOtf => 'استيراد الخط الأصلي (TTF / OTF)';

  @override
  String get cameraEndMustFollowStart =>
      'يجب أن تكون نهاية حركة الكاميرا بعد بدايتها.';

  @override
  String get addSceneMenuAction => 'إضافة مشهد';

  @override
  String get deleteScene => 'حذف المشهد';

  @override
  String get duplicateScene => 'تكرار المشهد';

  @override
  String get previewScene => 'معاينة المشهد';

  @override
  String get saveAsTemplate => 'حفظ كقالب';

  @override
  String get play => 'تشغيل';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get stopPreviewMenuAction => 'إيقاف المعاينة';

  @override
  String get backEditor => 'العودة للمحرر';

  @override
  String get addBackgroundMusic => 'إضافة موسيقى الخلفية';

  @override
  String get addSceneVoiceover => 'إضافة تعليق صوتي للمشهد';

  @override
  String get timelineZoom => 'تكبير التايملاين';

  @override
  String get timelineZoomOut => 'تصغير التايملاين';

  @override
  String get zoom => 'تكبير';

  @override
  String get zoomOut => 'تصغير';

  @override
  String get zoomFit => 'ملاءمة العرض';

  @override
  String get zoomSelection => 'تكبير التحديد';

  @override
  String get alignLeft => 'محاذاة لليسار';

  @override
  String get alignCenter => 'توسيط';

  @override
  String get moveTop => 'نقل للأعلى';

  @override
  String get moveBottom => 'نقل للأسفل';

  @override
  String get lockUnlock => 'قفل / فتح';

  @override
  String get showHide => 'إظهار / إخفاء';

  @override
  String get rename => 'إعادة تسمية';

  @override
  String get renameLibraryItem => 'إعادة تسمية عنصر المكتبة';

  @override
  String get name => 'الاسم';

  @override
  String get enterName => 'أدخل اسمًا';

  @override
  String manage(Object name) {
    return 'إدارة $name';
  }

  @override
  String startupFailed(Object error) {
    return 'تعذر بدء التطبيق: $error';
  }

  @override
  String recoverySaveFailed(Object error) {
    return 'تعذر حفظ نسخة الاستعادة: $error';
  }

  @override
  String audio(Object error) {
    return 'الصوت: $error';
  }

  @override
  String get quickPresets => 'مقاسات جاهزة';

  @override
  String get chooseDestinationEditDimensions => 'اختار المنصة أو عدّل الأبعاد';

  @override
  String get swapDimensions => 'تبديل الأبعاد';

  @override
  String get frameRateProgressive => 'معدل الإطارات · تدريجي';

  @override
  String
  get resolutionChangesKeepDrawingCoordinatesDifferentAspectRatioChangesVisibleCanvas =>
      'تغيير الدقة يحافظ على إحداثيات الرسم. تغيير نسبة الأبعاد يغيّر مساحة اللوحة الظاهرة.';

  @override
  String get transparencyProResCodecRequirement =>
      'الشفافية تحتاج ProRes 4444 أو 4444 XQ.';

  @override
  String get chooseFormatFitsNextStep => 'اختر الصيغة الأنسب لاستخدامك.';

  @override
  String get readyShareOnSocialMediaPlayOnMostDevices =>
      'للمشاركة على المنصات وتشغيل الفيديو على معظم الأجهزة.';

  @override
  String get compactVideoIncludesAudio => 'فيديو بحجم مناسب • يشمل الصوت';

  @override
  String get mp4CannotPreserveTransparencyChooseMovPng =>
      'MP4 لا يحفظ الشفافية. اختر MOV أو PNG.';

  @override
  String get exportUnavailableOnPlatform => 'غير متاح على هذه المنصة.';

  @override
  String get highQualityVideoEditingFinalCutOtherEditors =>
      'فيديو عالي الجودة للمونتاج في Final Cut وبرامج التحرير.';

  @override
  String get transparentBackgroundIncludesAudio => 'خلفية شفافة • يشمل الصوت';

  @override
  String get editingQualityLargerFileIncludesAudio =>
      'جودة للمونتاج • حجم أكبر • يشمل الصوت';

  @override
  String get chooseProRes4444ProjectSettingsAlpha =>
      'اختار ProRes 4444 في إعدادات المشروع للشفافية.';

  @override
  String get pngFramesZip => 'إطارات PNG · ZIP';

  @override
  String get numberedImageSequenceCompositingAnimationWorkflows =>
      'تسلسل صور مرقّم للتركيب والتحريك داخل برامج المونتاج.';

  @override
  String get preservesTransparencyNoAudio => 'يحفظ الشفافية • بدون صوت';

  @override
  String get losslessImagesNoAudio => 'صور بدون فقد جودة • بدون صوت';

  @override
  String get youLlChooseFileNameDestinationAfterRendering =>
      'ستختار اسم الملف ومكان حفظه بعد تجهيز التصدير.';

  @override
  String get startExport => 'بدء التصدير';

  @override
  String get renderingProjectFrames => 'جارٍ تجهيز إطارات مشروعك…';

  @override
  String get finalizingExportFile => 'جارٍ إنهاء وتجهيز ملف التصدير…';

  @override
  String get chooseWhereSaveWhenRenderingComplete =>
      'سيظهر اختيار مكان الحفظ بعد اكتمال التجهيز.';

  @override
  String get strokeColor => 'لون الخط';

  @override
  String get continueLabel => 'متابعة';

  @override
  String get fullHd => 'Full HD';

  @override
  String get arabicLanguage => 'العربية';

  @override
  String get englishLanguage => 'الإنجليزية';

  @override
  String get loadingAppInfo => 'جارٍ تحميل معلومات التطبيق…';

  @override
  String get appInfoLoadFailed =>
      'تعذّر تحميل معلومات التطبيق. يُرجى المحاولة مجددًا.';

  @override
  String get directorPauseFailed =>
      'تعذّر إيقاف الصوت مؤقتًا. لم تتغيّر مسودتك. حاول مرة أخرى.';

  @override
  String get untitledProject => 'مشروع بدون عنوان';

  @override
  String get fontCatalogRefreshFailed => 'تعذّر تحديث بعض قوائم الخطوط.';

  @override
  String get mcpServer => 'خادم MCP';

  @override
  String get mcpRunning => 'المشاركة مفعّلة';

  @override
  String get mcpTools => 'الأدوات • MCP';

  @override
  String get mcpStart => 'اتصل الآن';

  @override
  String get mcpDisclosure =>
      'يمكن للتطبيقات المحلية قراءة التغييرات غير المحفوظة. قد يرسل المساعد بيانات لنموذج خارجي. ينتهي الوصول بقطع الاتصال أو إغلاق المشروع.';

  @override
  String get mcpFailed => 'تعذّر تشغيل الخادم المحلي. حاول مرة أخرى.';

  @override
  String get mcpInstructions =>
      'الصق الأمر أولًا، ثم انسخ الرمز واضغط على Return في Terminal. امسح الحافظة بعد ذلك.';

  @override
  String get mcpCopyToken => 'نسخ الرمز السري';

  @override
  String get mcpVisualDisclosure =>
      'تشمل أيضًا أسماء الطبقات والنصوص الظاهرة والمخفية والمواضع وتوقيتات الكاميرا والصوت وصور المشاهد.';

  @override
  String get mcpVisualStart => 'المشاهد والصور';

  @override
  String get mcpVerified =>
      'تم التحقق من الاتصال بقراءة ملخص المشروع عبر وسيط المساعد.';

  @override
  String get mcpDesktop =>
      'اسأل المساعد «إيه محتوى مشروع MBSketch المفتوح؟» لو الأدوات مش ظاهرة، افتح MBSketch MCP Setup واختار نفس المساعد، وبعدها أعد تشغيل المساعد.';

  @override
  String get mcpTerminal => 'Terminal';

  @override
  String get mcpConnect => 'اختار المساعد';

  @override
  String get mcpSummary => 'ملخص المشروع';

  @override
  String get mcpSummaryDetails =>
      'معرّفات المشاهد والعناصر المحددة والأعداد والتوقيتات وأبعاد اللوحة.';

  @override
  String get mcpChoose => 'الصلاحيات';

  @override
  String get mcpOff => 'متوقف';

  @override
  String get mcpOnline => 'جاهز';

  @override
  String get mcpStarting => 'جارٍ التشغيل…';

  @override
  String get mcpProject => 'المشروع الحالي';

  @override
  String get mcpClaude => 'Claude';

  @override
  String get mcpCursor => 'Cursor';

  @override
  String get mcpAsk => 'اسأل قبل التعديل';

  @override
  String get mcpFull => 'وصول كامل';

  @override
  String get mcpReadHint => 'عرض المشاهد والصور من غير تعديل.';

  @override
  String get mcpAskHint => 'راجع كل تعديل للتوقيت أو القلم أو الضربات أو اليد.';

  @override
  String get mcpFullHint =>
      'تطبيق تعديلات التوقيت والقلم والضربات واليد فورًا مع إمكانية التراجع.';

  @override
  String get mcpAdvanced => 'إعدادات متقدمة';

  @override
  String get mcpReview => 'مراجعة مدة الرسم';

  @override
  String get mcpTiming => 'مدة المشروع بالثواني';

  @override
  String get mcpBefore => 'قبل';

  @override
  String get mcpAfter => 'بعد';

  @override
  String get mcpReviewHint =>
      'المدد بالثواني. قد يتغير توقيت العناصر التالية. ينتهي الطلب بعد خمس دقائق.';

  @override
  String get mcpWriteWarning =>
      'تقدر تطبيقات حسابك المحلية تطلب تعديلات كمان. الوصول الكامل بيطبّقها من غير تأكيد.';

  @override
  String get mcpPreviewTime => 'معاينة عند الثانية';

  @override
  String get mcpInkReview => 'مراجعة القلم والضربات';

  @override
  String get mcpHandReview => 'تغيير اليد في كل المشاهد';

  @override
  String get mcpTravel => 'انتقال القلم بين الضربات بوحدات الرسمة';

  @override
  String get mcpStrokeHint =>
      'التغيير على الرسمة دي فقط. ينتهي الطلب بعد خمس دقائق.';

  @override
  String get mcpHandHint =>
      'اليد الجديدة هتظهر في المشروع كله. ينتهي الطلب بعد خمس دقائق.';

  @override
  String get mcpRoute => 'ترتيب الضربات واتجاهها';

  @override
  String get mcpClient => 'Codex';

  @override
  String get mcpEndpoint => 'العنوان المحلي';

  @override
  String get mcpStop => 'قطع الاتصال';

  @override
  String get mcpReadOnly => 'للقراءة فقط';

  @override
  String get mcpCopyFailed => 'تعذّر النسخ إلى الحافظة. حاول مرة أخرى.';

  @override
  String get penInkStyle => 'نوع القلم';

  @override
  String get penInkStrength => 'قوة الضغط';

  @override
  String get penInkClassic => 'كلاسيكي';

  @override
  String get penInkPencil => 'رصاص';

  @override
  String get penInkMarker => 'ماركر';

  @override
  String get penInkBallpoint => 'حبر جاف';

  @override
  String get penInkBrush => 'فرشاة';

  @override
  String get retainPressureInk => 'الاحتفاظ بأثر ضغط القلم بعد الرسم';

  @override
  String get retainPressureInkHint =>
      'يظل اختلاف سُمك الخط وكثافة الحبر ظاهرًا في الكتابة ومسارات القلم بعد اكتمال الرسم.';
}
