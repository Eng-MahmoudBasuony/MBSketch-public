import 'package:flutter/material.dart';

const arabicStrings = <String, String>{
  'An export save dialog is already open.': 'يوجد حوار حفظ تصدير مفتوح بالفعل.',
  'The temporary export is unavailable. Export again.':
      'ملف التصدير المؤقت غير متاح. أعد التصدير.',
  'Choose a destination outside the temporary export.':
      'اختر مكان حفظ خارج مجلد التصدير المؤقت.',
  'Could not save the export. Choose another destination and try again.':
      'تعذر حفظ التصدير. اختر مكانًا آخر وحاول مجددًا.',
  'File saving is unavailable. Try again.':
      'حفظ الملفات غير متاح. حاول مجددًا.',
  'Could not complete the export. Try again or choose another format.':
      'تعذر إكمال التصدير. حاول مجددًا أو اختر صيغة أخرى.',
  'MP4 does not preserve transparency. Choose ProRes 4444 MOV or PNG frames.':
      'صيغة MP4 لا تحفظ الشفافية. اختر MOV بترميز ProRes 4444 أو إطارات PNG.',
  'Transparency requires ProRes 4444 or 4444 XQ.':
      'الشفافية تتطلب ProRes 4444 أو 4444 XQ.',
  'Saving export': 'جارٍ حفظ التصدير',
  'Export download started': 'بدأ تنزيل الملف المصدّر',
  'Temporary export files could not be removed.':
      'تعذر حذف ملفات التصدير المؤقتة.',
  'Export preferences could not be saved.': 'تعذر حفظ تفضيلات التصدير.',
  'Invalid library rename recovery data.':
      'بيانات استرجاع تغيير اسم عنصر المكتبة غير صالحة.',
  'Enter six or eight HEX digits.': 'أدخل ست أو ثماني خانات لكود HEX.',
  'Could not load more graphics. Try again.':
      'تعذر تحميل المزيد من الرسومات. حاول مرة أخرى.',
  'Scene settings changed. Reopen this dialog to review the latest values.':
      'تغيرت إعدادات المشهد. افتح الحوار مجددًا لمراجعة القيم الحالية.',

  "Saved generation session": "جلسة توليد محفوظة",
  "Stage: {stage}": "المرحلة: {stage}",
  "Completed images: {images}. Review and planning requests: {turns}.":
      "الصور المكتملة: {images}. طلبات المراجعة والتخطيط: {turns}.",
  "Resume saved generation": "استكمال التوليد المحفوظ",
  "Start a new generation": "بدء توليد جديد",
  "Diagnostic code: {code}": "رمز التشخيص: {code}",
  "Image generation": "توليد الصورة",
  "Checking the generated image": "فحص الصورة المُولّدة",
  "Visual review": "المراجعة البصرية",
  "Repair planning": "تخطيط التصحيح",
  "Preparing the reviewed image": "تجهيز الصورة المُراجعة",
  "Saving the image candidate": "حفظ الصورة المقترحة",
  "Checking and saving the generated image…":
      "جارٍ فحص الصورة المُولّدة وحفظها…",
  "Saving the reviewed image candidate…":
      "جارٍ حفظ الصورة المقترحة بعد مراجعتها…",
  "The generation connection was interrupted. The saved session can continue from its last completed stage.":
      "انقطع اتصال التوليد. يمكن استكمال الجلسة المحفوظة من آخر مرحلة مكتملة.",
  "The generation stage timed out. Completed images and reviews are saved; resume the session to continue.": "انتهت مهلة مرحلة التوليد. الصور والمراجعات المكتملة محفوظة؛ استكمل الجلسة للمتابعة.",
  "The generation account needs attention. Sign in again, then resume the saved session.": "حساب التوليد يحتاج إجراءً منك. سجّل الدخول مجددًا ثم استكمل الجلسة المحفوظة.",
  "The generation account limit was reached. Resume the saved session after the limit resets.": "وصل حساب التوليد إلى حد الاستخدام. استكمل الجلسة المحفوظة بعد تجدد الحد.",
  "The AI response is still invalid after automatic repair. The image and completed stages are saved; resume to retry this stage.": "ما زال رد الذكاء الاصطناعي غير صالح بعد التصحيح التلقائي. الصورة والمراحل المكتملة محفوظة؛ استكمل لإعادة محاولة هذه المرحلة.",
  "The service rejected this generation request. Completed stages are saved. Check the model and request before starting again.": "رفضت الخدمة طلب التوليد. المراحل المكتملة محفوظة. راجع النموذج والطلب قبل البدء مجددًا.",
  "The image service returned an unreadable image. Completed session stages are saved.":
      "أرجعت خدمة الصور صورة غير قابلة للقراءة. مراحل الجلسة المكتملة محفوظة.",
  "The generation session could not be saved. Check available storage and access, then retry. Approved artwork is unchanged.": "تعذر حفظ جلسة التوليد. راجع مساحة التخزين والصلاحيات ثم أعد المحاولة. الرسومات المعتمدة لم تتغير.",
  "The saved generation session is damaged. Start a new generation to preserve it separately and retry. Approved artwork is unchanged.": "جلسة التوليد المحفوظة تالفة. ابدأ توليدًا جديدًا للاحتفاظ بها منفصلة وإعادة المحاولة. الرسومات المعتمدة لم تتغير.",
  "The scene, references, account or model changed. Start a new generation; the previous session cannot replace the changed artwork.": "تغير المشهد أو المراجع أو الحساب أو النموذج. ابدأ توليدًا جديدًا؛ لا يمكن للجلسة السابقة استبدال الرسومات التي تغيرت.",
  "This generation session is already active in another window. Wait for it to finish or stop it there.":
      "جلسة التوليد تعمل بالفعل في نافذة أخرى. انتظر اكتمالها أو أوقفها هناك.",
  "The saved generation session reached its request limit. Completed work is preserved; start a new generation explicitly to try again.": "وصلت جلسة التوليد المحفوظة إلى حد الطلبات. العمل المكتمل محفوظ؛ ابدأ توليدًا جديدًا صراحةً للمحاولة مجددًا.",
  "Generation stopped. The saved session can continue from its last completed stage.":
      "توقف التوليد. يمكن استكمال الجلسة المحفوظة من آخر مرحلة مكتملة.",
  "Automatic repair could not resolve all visual differences. The images and review history are saved.": "لم ينجح التصحيح التلقائي في معالجة كل الاختلافات البصرية. الصور وسجل المراجعات محفوظة.",
  "This generation stage failed unexpectedly. Its diagnostic code and completed session stages are saved.": "فشلت مرحلة التوليد بشكل غير متوقع. رمز التشخيص والمراحل المكتملة محفوظة.",
  'Independent animation could not be verified. Completed preparation is saved; retry to continue. Approved artwork is unchanged.': 'تعذر التحقق من استقلال العناصر في الحركة. التجهيز المكتمل محفوظ؛ أعد المحاولة للاستكمال. الرسومات المعتمدة لم تتغير.',
  'The connectors cannot be separated safely from this artwork. The original is unchanged.':
      'لا يمكن فصل الأسهم عن هذه الرسمة بأمان. الأصل لم يتغير.',
  'Could not separate the artwork. The original is unchanged; retry the analysis.':
      'تعذر فصل عناصر الرسمة. الأصل لم يتغير؛ أعد التحليل.',
  'Select one reference artwork to separate its connectors.':
      'حدد رسمة مرجعية واحدة لفصل أسهمها.',
  'Review independent element timing': 'مراجعة توقيت العناصر المستقلة',
  'The project changed. Reopen artwork separation.':
      'تغير المشروع. أعد فتح فصل العناصر.',
  'Separate elements for independent timing':
      'فصل العناصر لتوقيت كل عنصر مستقلاً',
  'Extract each arrow into its own element using the original pixels. Review before applying; Undo restores the original.': 'استخرج كل سهم كعنصر مستقل من بكسلات الأصل. راجع النتيجة قبل التطبيق؛ التراجع يعيد الأصل.',
  'Analyze element separation': 'تحليل فصل العناصر',
  'Apply separation': 'تطبيق الفصل',
  'Connections are added as separate editable elements when preparing the scene.':
      'الأسهم تُضاف كعناصر مستقلة قابلة للتعديل عند تجهيز المشهد.',
  'Separating complete subjects…': 'فصل العناصر المكتملة…',
  'Reviewing independent source elements…':
      'مراجعة استقلال عناصر الرسم الأصلي…',
  'Converting completed elements…': 'تحويل العناصر المكتملة…',
  'Preparing independent native connectors…': 'تجهيز الأسهم كعناصر مستقلة…',
  'Correcting the isolated scene draft…': 'تصحيح مسودة المشهد المعزولة…',
  'Reviewing the connected scene…': 'مراجعة المشهد بعد إضافة الأسهم…',
  'Manual source regions are preserved. Independent animation needs a reviewed new arrangement before this scene can be added.': 'مناطق الرسم اليدوية محفوظة. يحتاج المشهد إلى تكوين جديد مُراجع قبل إضافته بعناصر مستقلة للحركة.',
  'Default': 'الافتراضي',
  'Loading default style…': 'جارٍ تحميل الأسلوب الافتراضي…',
  'Built-in style · {count} references': 'أسلوب مدمج · {count} صور مرجعية',
  'Customize a copy': 'تخصيص نسخة',
  'Copy of {name}': 'نسخة من {name}',
  'Could not load the built-in style. Your saved profiles are still available.':
      'تعذر تحميل الأسلوب المدمج. بروفايلاتك المحفوظة ما زالت متاحة.',
  'Add reference images to this profile before using it for image generation.':
      'أضف صورًا مرجعية إلى البروفايل قبل استخدامه لتوليد الصور.',
  'AI reference profiles use image artwork. Choose a single reference to enable technical teaching layouts.': 'بروفايلات المرجع تستخدم رسومات مُولّدة كصور. اختر مرجعًا منفردًا لتفعيل تكوينات الشرح التقني القابلة للتحرير.',
  "Design profiles": "بروفايلات التصميم",
  "Profiles include fonts, drawing style and AI reference images. Using a profile affects the next plan; existing artwork and manual edits stay unchanged.": "البروفايل يجمع الخطوط وأسلوب الرسم وصور مرجع الذكاء الاصطناعي. اختياره يؤثر على الخطة الجديدة، مع الحفاظ على الرسومات والتعديلات اليدوية الموجودة.",
  "Could not load or save profiles. Your saved catalog was kept.":
      "تعذر تحميل البروفايلات أو حفظها. تم الحفاظ على المكتبة المحفوظة.",
  "New profile": "بروفايل جديد",
  "Save current design as profile": "حفظ التصميم الحالي كبروفايل",
  "Edit design profile": "تعديل بروفايل التصميم",
  "Profile name": "اسم البروفايل",
  "AI drawing direction": "توجيه رسم الذكاء الاصطناعي",
  "Reference images guide illustration style, not subjects or wording. Vector drawing preserves editable paths; texture requires image generation.": "صور المرجع توجه أسلوب الرسم، وليس الموضوعات أو النصوص. الرسم المتجه يحافظ على المسارات القابلة للتحرير؛ والخامات تحتاج توليد صور.",
  "What to follow from this reference": "ما الذي يُتّبع من هذا المرجع",
  "Add AI reference image": "إضافة صورة مرجع للذكاء الاصطناعي",
  "Could not save or validate the profile. Your edits are kept. Check the name, images and storage, then retry.": "تعذر حفظ البروفايل أو التحقق منه. تعديلاتك محفوظة في النافذة. راجع الاسم والصور والتخزين ثم أعد المحاولة.",
  "Clear next-plan profile": "إلغاء بروفايل الخطة الجديدة",
  "Profile selected for the next plan. Existing artwork and manual edits are unchanged.": "تم اختيار البروفايل للخطة الجديدة. الرسومات والتعديلات اليدوية الموجودة لم تتغير.",
  "This AI connection cannot send multiple reference images. Your saved work is unchanged.": "اتصال الذكاء الاصطناعي الحالي لا يدعم إرسال عدة صور مرجعية. لم يتغير العمل المحفوظ.",

  'Saved preparation does not match the current operation context. It was kept. Restore the matching input or start a new operation explicitly.': 'التحضير المحفوظ لا يطابق سياق العملية الحالية. تم الاحتفاظ به. استعد المدخلات المطابقة أو ابدأ عملية جديدة صراحةً.',
  'Restoring pending preparation for review…':
      'استعادة التحضير المعلّق لإجراء المراجعة…',
  "Generation stopped at the operation budget. Reserved requests remain counted, including cancelled or uncertain requests.": "توقف التوليد عند ميزانية العملية. تظل الطلبات المحجوزة محسوبة، بما فيها الملغاة أو غير معروفة النتيجة.",
  "The current scene plan cannot finish within the remaining operation budget. Planning requests are already counted. No new request was sent at this checkpoint.": "لا يمكن إكمال خطة المشاهد الحالية بالميزانية المتبقية. طلبات التخطيط محسوبة بالفعل. لم يُرسل طلب جديد عند نقطة الفحص هذه.",
  "The operation budget could not be verified. No new generation request was sent.":
      "تعذر التحقق من ميزانية العملية. لم يُرسل طلب توليد جديد.",
  "The account, model or operation input changed. Start a new operation explicitly before continuing; previous requests remain counted.": "تغيّر الحساب أو النموذج أو مدخل العملية. ابدأ عملية جديدة صراحةً للمتابعة؛ وتظل الطلبات السابقة محسوبة.",
  "Operation request limits": "حدود طلبات العملية",
  "Text and vision requests": "طلبات النص والتحليل البصري",
  "Image requests": "طلبات الصور",
  "Enter valid whole request limits.":
      "أدخل حدودًا صحيحة للطلبات بأعداد كاملة.",
  "Start new operation": "بدء عملية جديدة",
  "Limits count generation requests, not money or tokens. Failures, cancellations and uncertain results remain counted. Raising a limit authorizes more requests for this operation.": "الحدود لعدد طلبات التوليد، وليست مبلغًا أو عدد رموز. يظل الفشل والإلغاء والنتائج غير المعروفة محسوبًا. رفع الحد يسمح بطلبات إضافية لهذه العملية.",
  "Operation requests: text {text}/{textLimit}, images {images}/{imageLimit}":
      "طلبات العملية: النص {text}/{textLimit}، الصور {images}/{imageLimit}",
  "A new operation starts on the next request. Previous reservations remain in history.": "تبدأ العملية الجديدة عند الطلب التالي. تبقى الحجوزات السابقة محفوظة في السجل.",
  "Planning uses requests too. The scene structure and request minimum are unknown until planning finishes; retries and repairs may need more.": "التخطيط يستهلك طلبات أيضًا. لا يُعرف تقسيم المشاهد والحد الأدنى للطلبات قبل اكتمال التخطيط؛ وقد تحتاج الإعادات والإصلاحات المزيد.",
  "Minimum remaining: {minimum} text requests; {illustrated} if unknown boards need illustrations. Known images: {images}. Retries and repairs are additional.": "الحد الأدنى المتبقي: {minimum} طلبًا نصيًا؛ و{illustrated} إذا احتاجت اللوحات غير المحددة رسومات مصورة. الصور المعروفة: {images}. الإعادات والإصلاحات إضافية.",

  'Technical scenes already contain editable elements. Image boards are separated and converted as needed. Completed work is reused.': 'المشاهد التقنية تحتوي عناصر قابلة للتحرير بالفعل. اللوحات المصورة تُفصل وتُجهز عند الحاجة، مع استخدام العمل المكتمل دون إعادته.',
  'The selected code font does not cover every character.':
      'خط الكود المختار لا يدعم كل الحروف.',
  'New videos reuse Visual Reference Studio. Technical scenes keep code and labels editable; illustrated scenes use your visual reference. Attached audio controls scene timing.': 'الفيديوهات الجديدة تستخدم استوديو المرجع البصري. المشاهد التقنية تحافظ على كود ونصوص قابلة للتحرير، واللوحات المصورة تستخدم مرجعك البصري. الصوت المرفق يحدد توقيت المشاهد.',
  'Approve technical scene': 'اعتماد المشهد التقني',
  'Technical scene — code and elements remain editable.':
      'مشهد تقني — الكود والعناصر تظل قابلة للتحرير.',
  'Use technical teaching styles for new scenes':
      'استخدام ستايلات الشرح التقني للمشاهد الجديدة',
  'Configuration files, Dart code, device screens and diagnostics use editable text. Existing approved artwork is kept.': 'ملفات الإعدادات وكود Dart وشاشات الأجهزة والأخطاء تستخدم نصوصًا قابلة للتحرير، مع الاحتفاظ بالرسومات المعتمدة الموجودة.',
  'Each scene is composed and approved independently, then added in order.':
      'يتم تكوين كل مشهد واعتماده بشكل مستقل، ثم إضافته بالترتيب.',
  'Could not prepare a readable technical scene. Saved artwork is unchanged.':
      'تعذر تجهيز مشهد تقني واضح القراءة. الرسومات المحفوظة لم تتغير.',
  'Native technical artwork needs review.': 'عناصر المشهد التقني تحتاج مراجعة.',
  'Technical teaching styles currently require a 16:9 canvas.':
      'ستايلات الشرح التقني تحتاج حاليًا سبورة بنسبة 16:9.',
  'Technical layout cannot fall back to image lettering':
      'لا يمكن استبدال النص التقني بكتابة مرسومة داخل صورة.',
  "Automatic plan contains an invalid board role. Use overview or detail.":
      "خطة الإخراج تحتوي دور لوحة غير صالح. استخدم سبورة رئيسية أو لوحة شرح.",
  "Automatic plan needs at least one board.":
      "خطة الإخراج تحتاج لوحة واحدة على الأقل.",
  "Automatic plan repeats a board key. Give each distinct board a unique key.":
      "خطة الإخراج تكرر معرّف لوحة. تحتاج كل لوحة مختلفة معرّفًا مستقلًا.",
  "Automatic plan refers to an unknown board. Use a declared board key.": "خطة الإخراج تشير إلى لوحة غير معرّفة. استخدم معرّف لوحة موجودة في الخطة.",
  "Automatic plan contains an unused board. Include it in the narration or remove it.": "خطة الإخراج تحتوي لوحة غير مستخدمة. اربطها بجزء من الكلام أو احذفها من الخطة.",
  "Automatic plan has multiple overview boards. Reuse one overview board key throughout the lesson.": "خطة الإخراج تحتوي أكثر من سبورة رئيسية. أعد استخدام نفس السبورة الرئيسية خلال الشرح.",
  "Automatic plan needs one shared overview board for multiple detail topics.":
      "خطة الإخراج تحتاج سبورة رئيسية مشتركة لموضوعات الشرح المختلفة.",
  "Automatic plan must begin on the shared overview board.":
      "خطة الإخراج يجب أن تبدأ بالسبورة الرئيسية المشتركة.",
  "Automatic plan switches detail topics without returning to the shared overview. Assign a spoken transition to that overview before the next detail board.": "خطة الإخراج تنتقل بين موضوعات مختلفة دون الرجوع للسبورة الرئيسية. اربط جملة الانتقال بالسبورة قبل لوحة شرح الموضوع التالي.",
  "Save an original backup, then rebuild narration timing and replace old drawings and cameras between the first and last chosen recordings. Keep outside scenes and source audio; locked or hidden drawings stay protected.": "احفظ نسخة أصلية، ثم أعد بناء التوقيت واستبدل الرسومات والكاميرات القديمة بين أول وآخر تسجيل مختار. تُحفظ المشاهد خارج النطاق والصوت الأصلي، وتظل الرسومات المقفلة أو المخفية محمية.",

  "Checking generated artwork integrity…":
      "جارٍ التحقق من سلامة الرسومات المولّدة…",
  "Connecting the illustrated teaching units…":
      "جارٍ ربط وحدات الشرح المرسومة…",
  "Reviewing the connected illustration…":
      "جارٍ مراجعة لوحة الشرح بعد ربط عناصرها…",
  "The connected illustration needs a visual review. The original project was kept.":
      "لوحة الشرح المرتبطة تحتاج مراجعة بصرية. تم الحفاظ على المشروع الأصلي.",
  "Invalid automatic illustration relationships.":
      "علاقات الشرح المرسوم غير صالحة.",
  "Artwork preparation lost visible details. The original project was kept.":
      "تجهيز الرسم فقد تفاصيل ظاهرة. تم الحفاظ على المشروع الأصلي.",
  "Invalid artwork comparison.": "مقارنة الرسومات غير صالحة.",
  'Generated artwork cannot be animated as independent complete elements. The original project was kept.': 'الرسم المولّد لا يسمح بتحريك عناصر كاملة ومستقلة بأمان. تم الحفاظ على المشروع الأصلي.',
  'Could not complete the artwork integrity review. The original project was kept.':
      'تعذر إكمال فحص سلامة الرسومات. تم الحفاظ على المشروع الأصلي.',
  'Refining complete scene elements without redrawing…':
      'تحسين فصل عناصر المشهد الكاملة دون إعادة الرسم…',
  'Reusing reviewed scene preparation…':
      'جارٍ إعادة استخدام تجهيز المشاهد المتحقق منه…',
  'Saving reviewed scene preparation…': 'جارٍ حفظ تجهيز المشاهد المتحقق منه…',
  "Separated artwork lost visible details. The approved board was kept intact for pen drawing; its parts are not individually animated.": "فصل الرسم فقد تفاصيل ظاهرة. احتُفظ باللوحة المعتمدة سليمة للرسم بالقلم؛ ولن تتحرك أجزاؤها منفردة.",

  "Choose narration scenes in timeline order. Regular creation keeps existing timing. Direct from audio saves an original backup and replaces the range from the first to last chosen recording, including silent drawings and cameras between them. Scenes outside that range are preserved.": "اختر مشاهد التعليق بترتيب التايملاين. الإنشاء المعتاد يحافظ على التوقيت الموجود. الإخراج التلقائي يحفظ نسخة أصلية ويستبدل النطاق من أول لآخر تسجيل مختار، بما فيه الرسومات والكاميرات التي بلا صوت بينهما. تُحفظ المشاهد خارج النطاق.",
  "Project audio selected. Direct from audio backs up the original and rebuilds the range between chosen recordings, replacing silent drawings and cameras inside it. Regular creation keeps existing scene timing.": "تم اختيار أصوات المشروع. الإخراج التلقائي يحفظ نسخة أصلية ويعيد بناء النطاق بين التسجيلات المختارة، ويستبدل الرسومات والكاميرات التي بلا صوت داخله. الإنشاء المعتاد يحافظ على توقيت المشاهد.",

  "Direct from audio": "إخراج تلقائي من الصوت",
  'Automatic direction could not route every required arrow safely between scene elements. The original project and manual edits were kept.': 'تعذر توصيل كل الأسهم المطلوبة بمسارات آمنة بين عناصر المشهد دون تداخل مع الرسومات أو الأسهم الأخرى. تم الحفاظ على المشروع الأصلي والتعديلات اليدوية.',
  "The connector has no safe route around the artwork. The change was not applied.":
      "لا يوجد مسار آمن للسهم حول الرسومات. لم يُطبَّق التغيير.",
  "Automatic direction stopped before rebuilding the project. The original project was kept.": "توقف الإخراج التلقائي قبل إعادة بناء المشروع. تم الحفاظ على المشروع الأصلي.",
  "Keep automatic visual direction within 2000 characters.":
      "اكتب توجيه الرسم للإخراج التلقائي في حدود ٢٠٠٠ حرف.",
  "Automatically direct the selected audio: back up the original, rebuild scene timing and connected reference-style boards, preserve the original voice and review the result.": "أخرج الصوت المختار تلقائيًا: احفظ نسخة أصلية، وأعد بناء توقيت المشاهد ولوحات مترابطة بأسلوب المرجع، مع الحفاظ على الصوت الأصلي ومراجعة النتيجة.",
  "Rebuild the chosen narration scenes and their timing after saving an original backup. Keep source audio; remove old placement gaps. Locked or hidden artwork stays protected.": "أعد بناء مشاهد التعليق المختارة وتوقيتها بعد حفظ نسخة أصلية. احتفظ بالصوت وأزل فراغات التوزيع القديمة. الرسومات المقفلة أو المخفية تظل محمية.",
  "Automatic direction needs audio, a style reference and original-project backup support.": "الإخراج التلقائي يحتاج صوتًا ومرجع ستايل وإمكانية حفظ نسخة أصلية من المشروع.",
  "Attach narration before automatic direction.":
      "أرفق التعليق الصوتي قبل الإخراج التلقائي.",
  "Automatic direction cannot replace unselected audio. Select the narration scenes in this range or choose a smaller range.": "لا يمكن للإخراج التلقائي استبدال صوت غير مختار. اختر مشاهد التعليق داخل هذا النطاق أو اختر نطاقًا أصغر.",
  "Saving the original project before automatic direction…":
      "جارٍ حفظ نسخة أصلية قبل الإخراج التلقائي…",
  "Planning connected scenes from the recording…":
      "جارٍ تخطيط مشاهد مترابطة من التسجيل…",
  "Invalid automatic direction plan.": "خطة الإخراج التلقائي غير صالحة.",
  "Invalid transcript correction.": "تصحيح التفريغ غير صالح.",

  'New videos use Visual Reference Studio to compose complete scenes, separate elements and synchronize attached audio. Lettering inside generated artwork is part of the drawing. Existing element revisions preserve native text.': 'الفيديوهات الجديدة تستخدم استوديو المرجع البصري لتكوين مشاهد كاملة وفصل عناصرها ومزامنة الصوت المرفق. الكتابة داخل الرسومات المُولّدة جزء من الرسم. تعديل العناصر الموجودة يحافظ على النصوص الأصلية القابلة للتحرير.',
  'Planning visual scenes from narration…':
      'جارٍ تقسيم المحتوى إلى مشاهد بصرية…',
  'Generating complete visual scenes…': 'جارٍ رسم المشاهد البصرية كاملة…',
  'Separating visual scene elements…': 'جارٍ فصل عناصر المشاهد البصرية…',
  'Preparing visual scene elements…': 'جارٍ تجهيز عناصر المشاهد البصرية…',
  'Visual scene production is unavailable. No artwork was changed.':
      'إنتاج المشاهد البصرية غير متاح. لم تتغير الرسومات.',
  'Visual scene preparation needs review.':
      'تجهيز المشاهد البصرية يحتاج إلى مراجعة.',

  'Reference texture is applied to individual illustrations. Text stays editable. Images retain the element entrance settings; request vector artwork if you prefer pen strokes.': 'خامة المرجع تُطبّق على كل رسمة منفصلة، والنصوص تظل قابلة للتحرير. الصور تستخدم إعدادات ظهور العنصر؛ اطلب رسومات متجهة لو تفضّل حركة القلم.',
  'Generating reference-style artwork. This may take several minutes; you can stop.': 'جارٍ توليد رسومات بخامة مرجع الستايل. قد يستغرق عدة دقائق؛ يمكنك الإيقاف.',
  'Automatic visual review stopped at its limit. Completed edits remain undoable. Review the preview and send a specific follow-up for remaining issues.': 'توقفت المراجعة البصرية التلقائية عند حدّها. التعديلات المكتملة قابلة للتراجع. راجع المعاينة وحدد المشكلة المتبقية في طلب جديد.',
  'The director response timed out. Completed edits remain undoable. Retry with a specific request; do not recreate completed scenes.': 'انتهت مهلة رد مخرج الفيديو. التعديلات المكتملة قابلة للتراجع. أعد المحاولة بطلب محدد دون إعادة إنشاء المشاهد المكتملة.',
  'Reviewing the drawing against every design reference…':
      'جارٍ مراجعة الرسم مقابل كل مراجع التصميم…',
  'Correcting the drawing automatically using the visual review…':
      'جارٍ تصحيح الرسم تلقائيًا بناءً على المراجعة البصرية…',
  'Replanning the drawing automatically to resolve repeated visual differences…':
      'جارٍ إعادة تخطيط الرسم تلقائيًا لمعالجة الاختلافات البصرية المتكررة…',
  'Automatic correction and replanning could not resolve the remaining visual differences. Saved artwork is unchanged.': 'لم يتمكن التصحيح وإعادة التخطيط التلقائي من معالجة الاختلافات البصرية المتبقية. لم تتغير الرسومات المحفوظة.',
  'Generation stopped. Saved artwork is unchanged.':
      'تم إيقاف التوليد. لم تتغير الرسومات المحفوظة.',
  'The image still differs from the design references after visual review. Saved artwork is unchanged. Refine the profile or scene brief and retry.': 'ما زالت الصورة مختلفة عن مراجع التصميم بعد المراجعة البصرية. لم تتغير الرسومات المحفوظة. وضّح البروفايل أو وصف المشهد وأعد المحاولة.',
  'Visual review of the design references is unavailable. Saved artwork is unchanged. Use a connection that supports multiple images.': 'المراجعة البصرية لمراجع التصميم غير متاحة. لم تتغير الرسومات المحفوظة. استخدم اتصالًا يدعم صورًا متعددة.',
  'Reference-style image generation is unavailable. No artwork was changed. Choose vector artwork explicitly or retry with image generation available.': 'توليد صور بخامة المرجع غير متاح. لم تُغيّر الرسومات. اختر الرسومات المتجهة صراحةً أو أعد المحاولة عندما يتاح توليد الصور.',
  'Artwork generation timed out. No candidate artwork was committed. Retry or stop the request.': 'انتهت مهلة توليد الرسم. لم يُعتمد أي رسم مرشح. أعد المحاولة أو أوقف الطلب.',
  'Attach image': 'إرفاق صورة',
  'Edit scope': 'نطاق التعديل',
  'Elements named or shown in your request':
      'العناصر المذكورة أو الظاهرة في طلبك',
  'Selected elements only': 'العناصر المحددة فقط',
  'Current scene': 'المشهد الحالي',
  'Target screenshot': 'صورة العناصر المطلوبة',
  'Style reference': 'مرجع الستايل',
  'Attach target screenshot': 'إرفاق صورة العناصر',
  'Attach style reference': 'إرفاق مرجع الستايل',
  'Preparing reference image…': 'جارٍ تجهيز الصورة المرجعية…',
  'Revising the requested artwork…': 'جارٍ تعديل الرسومات المطلوبة…',
  'Could not attach the image. Use a PNG or JPEG up to 10 MB with a visual model.': 'تعذر إرفاق الصورة. استخدم PNG أو JPEG حتى 10 ميجابايت مع نموذج يدعم الصور.',
  'The project or canvas changed. Reopen the video director.':
      'تغيّر المشروع أو مقاس اللوحة. افتح مخرج الفيديو من جديد.',
  "Download speech model (574 MB)": "تنزيل نموذج تفريغ الصوت (574 ميجابايت)",
  "Downloading the speech model…": "جارٍ تنزيل نموذج تفريغ الصوت…",
  "Reconnect": "إعادة الاتصال",
  "Send": "إرسال",
  "Stopping…": "جارٍ الإيقاف…",
  "Video preview": "معاينة الفيديو",

  'Discuss': 'مناقشة',
  'Create and edit': 'إنشاء وتعديل',
  'Revising the selected drawing…': 'جارٍ تعديل الرسم المحدد…',
  "Video director": "مخرج الفيديو",
  "Thinking about your video…": "جارٍ التفكير في الفيديو…",
  "Planning complete scenes…": "جارٍ تخطيط المشاهد كاملة…",
  "Generating scene drawings…": "جارٍ تجهيز رسومات المشاهد…",
  "Synchronizing drawings with the recording…":
      "جارٍ مزامنة الرسومات مع التسجيل…",
  "Applying scene edits…": "جارٍ تطبيق تعديلات المشهد…",
  "Rendering a review frame…": "جارٍ رسم فريم للمراجعة…",
  "Saving the project…": "جارٍ حفظ المشروع…",
  "Choose export settings and destination": "اختر إعدادات التصدير ومكان الحفظ",
  "Reviewing the result…": "جارٍ مراجعة النتيجة…",
  "Could not restore the director conversation.":
      "تعذّر استعادة محادثة مخرج الفيديو.",
  "Enter a request or script within the allowed length.":
      "اكتب طلبًا أو اسكريبت ضمن الحد المسموح.",
  "The director reached the step limit. Review the project and continue the conversation.":
      "وصل المساعد لحد خطوات الطلب. راجع المشروع وأكمل المحادثة.",
  "The project changed. Send your request again to use the current project.":
      "تغيّر المشروع. أرسل طلبك مجددًا للعمل على حالته الحالية.",
  "The director returned an invalid operation. Completed edits remain undoable.":
      "اقترح المساعد عملية غير صالحة. التعديلات المكتملة تظل قابلة للتراجع.",
  "Could not complete the director request. Completed edits remain undoable.":
      "تعذّر إكمال الطلب. التعديلات المكتملة تظل قابلة للتراجع.",
  "Transcribing the recording…": "جارٍ تفريغ التسجيل…",
  "Could not analyze the recording. Check the speech model and audio file.":
      "تعذّر تحليل التسجيل. تحقق من نموذج التفريغ وملف الصوت.",
  "Describe your video, paste a script, or attach a recording. Discuss the direction and ask the director to create it. Changes can be undone in the editor.": "صف الفيديو أو أضف الاسكريبت أو التسجيل. ناقش الاتجاه واطلب من المساعد إنشاءه. يمكنك التراجع عن التعديلات من المحرر.",
  "You": "أنت",
  "Review the transcript before creating scenes.":
      "راجع النص المفرّغ قبل إنشاء المشاهد.",
  "Remove recording": "إزالة التسجيل",
  "Message or video script": "رسالة أو اسكريبت الفيديو",
  "Attach recording": "إرفاق تسجيل",
  'Use project audio': 'استخدام أصوات المشروع',
  'Project narration': 'التعليق الصوتي للمشروع',
  'Reading project narration…': 'جارٍ قراءة أصوات المشروع…',
  'Transcribing project narration…': 'جارٍ تفريغ أصوات المشروع بالترتيب…',
  'Choose narration scenes in timeline order. Creating the video replaces their drawings in one Undo step; audio, cameras and scene timing stay unchanged. Unselected scenes are preserved.': 'اختر مشاهد التعليق الصوتي حسب ترتيب التايملاين. إنشاء الفيديو يستبدل رسوماتها بخطوة تراجع واحدة، مع الحفاظ على الصوت والكاميرا وتوقيت المشاهد. المشاهد غير المختارة لا تتغير.',
  'No audible narration was found in the project. Add audio to a scene first.':
      'لا يوجد تعليق صوتي مسموع داخل المشروع. أضف صوتًا لأحد المشاهد أولًا.',
  'Use selected audio': 'استخدام الأصوات المختارة',
  'Project audio selected. Creating replaces drawings in the chosen scenes; audio and timeline stay unchanged.': 'تم اختيار أصوات المشروع. الإنشاء يستبدل رسومات المشاهد المختارة مع الحفاظ على الصوت والتايملاين.',
  'Project audio changed. Choose the project audio again.':
      'تغيّر المشروع أو الصوت. اختر أصوات المشروع من جديد.',
  'Could not analyze project narration. Check the selected clips and speech model.':
      'تعذّر تحليل أصوات المشروع. تحقق من المقاطع المختارة ونموذج التفريغ.',
  'Choose at least one narration scene.':
      'اختر مشهد تعليق صوتي واحدًا على الأقل.',
  'Project narration needs a valid transcript.':
      'التعليق الصوتي للمشروع يحتاج إلى تفريغ صالح.',
  'Selected scenes contain locked or hidden drawings. Unlock or show them before replacing the drawings.': 'المشاهد المختارة تحتوي رسومات مقفلة أو مخفية. افتح قفلها أو أظهرها قبل استبدال الرسومات.',
  'Generated drawings would change the project timing. No scenes were changed.':
      'الرسومات المولّدة ستغيّر توقيت المشروع. لم يتغير أي مشهد.',
  'Project narration needs one complete board per selected scene. No scenes were changed.':
      'التعليق الصوتي يحتاج لوحة كاملة واحدة لكل مشهد مختار. لم يتغير أي مشهد.',
  'Attach a style reference before generating project scenes in reference-image mode.':
      'أرفق مرجع ستايل قبل توليد مشاهد المشروع بوضع الصور المرجعية.',

  'Pen tip X (%)': 'سن القلم أفقيًا (%)',
  'Pen tip Y (%)': 'سن القلم رأسيًا (%)',
  'Enter a percentage from 0 to 100.': 'أدخل نسبة من صفر إلى 100.',
  'Adjust imported hand': 'ضبط اليد المستوردة',
  'Click the pen tip in the image to align it with the drawing.':
      'اضغط على سن القلم في الصورة لمحاذاته مع الرسم.',
  'Pen tip alignment': 'محاذاة سن القلم',
  'Imported hand size': 'حجم اليد المستوردة',
  'Reset hand alignment': 'استعادة محاذاة اليد',
  'Drawing & hand': 'الرسم واليد',
  'Import custom hand PNG': 'إضافة يد مخصصة بصيغة PNG',
  'Could not import the drawing hand. Choose a valid PNG image.':
      'تعذّرت إضافة اليد. اختر صورة PNG صالحة.',
  'Drawing settings changed. Reopen this dialog.':
      'تغيّرت إعدادات الرسم. افتح هذه النافذة من جديد.',
  'Video tools are missing from this build. Use the complete macOS application.': 'أدوات الفيديو غير موجودة في هذا البناء. استخدم نسخة macOS الكاملة من التطبيق.',
  'Save portable copy': 'حفظ نسخة محمولة',
  'Open video document or portable folder':
      'فتح مشروع فيديو أو مجلد نسخة محمولة',
  'Video package': 'مشروع فيديو',
  'Copies the video, drawings and audio into one movable folder. Your original save location stays unchanged.': 'ينسخ الفيديو والرسومات والصوت في مجلد واحد يمكن نقله. يظل مكان حفظ المشروع الأصلي كما هو.',
  'Folder name': 'اسم المجلد',
  'Use a short folder name without slashes or reserved characters.':
      'استخدم اسم مجلد قصيرًا دون شرطات مسار أو رموز محجوزة.',
  'Cancelling copy…': 'جارٍ إلغاء النسخ…',
  'The copy could not be saved. Choose another folder or name; existing files are unchanged.':
      'تعذّر حفظ النسخة. اختر مجلدًا أو اسمًا آخر؛ الملفات الموجودة لم تتغيّر.',
  'Copy cancelled.': 'أُلغي النسخ.',
  'Portable copy saved. Open its folder to resume on another location.':
      'حُفظت النسخة المحمولة. افتح مجلدها لمتابعة العمل بعد نقلها.',
  'Choose folder and save copy': 'اختيار مكان وحفظ النسخة',
  'Add a library annotation': 'إضافة علامة من المكتبة',
  'Add annotation': 'إضافة العلامة',
  'Choose another graphic': 'اختيار رسم آخر',
  'Draw a box where this annotation should appear. Its proportions are preserved.':
      'ارسم مربعًا في مكان ظهور العلامة. ستُحفظ نسب أبعادها دون تشويه.',
  'The video changed. Reopen library insertion.':
      'تغيّر الفيديو. افتح إضافة العلامة من المكتبة من جديد.',
  'Library artwork could not be prepared.':
      'تعذّر تجهيز رسم المكتبة. حاول مرة أخرى.',
  'Video audio': 'صوت الفيديو',
  'Drawing sound clips cannot overlap.':
      'مقاطع صوت الرسم لا يمكن أن تتداخل مع بعضها.',
  'Play only while the pen draws': 'تشغيل أثناء حركة القلم فقط',
  'Silences this clip after drawing completes or when tracking is lost.':
      'يسكت هذا المقطع بعد اكتمال الرسم أو عند فقد هدف التتبّع.',
  'Original video audio': 'الصوت الأصلي للفيديو',
  'This video has no original audio.': 'هذا الفيديو لا يحتوي على صوت أصلي.',
  'Add audio': 'إضافة صوت',
  'Audio position (seconds)': 'بداية المقطع في الفيديو (ثانية)',
  'Audio position must be within the video.':
      'حدّد بداية المقطع داخل مدة الفيديو.',
  'Audio extends beyond the source video.':
      'الصوت يتجاوز نهاية الفيديو. قصّ المقطع أو عدّل بدايته قبل التطبيق.',
  'The video or audio changed. Reopen audio editing.':
      'تغيّر الفيديو أو الصوت. افتح تعديل الصوت من جديد.',
  'Correct target on this frame': 'تصحيح الهدف على هذا الفريم',
  'Draw a box around the same target on the paused frame. Only this frame is corrected; reanalyse from here to update the following interval.': 'ارسم مربعًا حول نفس الهدف على الفريم المتوقف. يُصحّح هذا الفريم فقط؛ أعد التحليل من هنا لتحديث الجزء التالي.',
  'Video annotation': 'الشرح على فيديو',
  'Import a video, pause on a target, then draw and review tracking.':
      'استورد فيديو، وتوقّف عند الهدف، ثم ارسم وراجع التتبّع.',
  'Choose a video file.': 'اختر ملف فيديو.',
  'Checking video frames and source identity…':
      'فحص فريمات الفيديو وبصمة المصدر…',
  'Close this workspace and retry importing the video.':
      'أغلق مساحة الفيديو ثم حاول الاستيراد مجددًا.',
  'Import video': 'استيراد فيديو',
  'End (s)': 'النهاية (ث)',
  'Only this interval is analysed. Manual corrections and other intervals are preserved.':
      'يُحلّل هذا الجزء فقط، مع الحفاظ على التصحيحات اليدوية وبقية المسار.',
  'Valid tracking frames: {valid} / {total}':
      'فريمات التتبّع الصالحة: {valid} / {total}',
  'Tracking could not be prepared. Check the selected interval and retry.':
      'تعذّر تجهيز التتبّع. راجع الفترة المحددة وحاول مجددًا.',
  'The target or video changed. Reopen tracking review.':
      'تغيّر الهدف أو الفيديو. افتح مراجعة التتبّع من جديد.',
  'Analyse interval': 'تحليل الجزء المحدد',
  'Select tracking target': 'تحديد هدف التتبّع',
  'Draw a box around the target. Set the content area to exclude fixed toolbars.': 'ارسم مربعًا حول الهدف. حدّد منطقة المحتوى لاستبعاد أشرطة الأدوات الثابتة.',
  'Tracking target': 'هدف التتبّع',
  'Content area': 'منطقة المحتوى',
  'Pause on the selected frame to continue.':
      'توقّف على الفريم المحدد للمتابعة.',
  'Select a larger target area.': 'حدّد منطقة أكبر للهدف.',
  'The content area must contain the target.':
      'يجب أن تشمل منطقة المحتوى الهدف بالكامل.',
  'Review tracking': 'مراجعة التتبّع',
  'Review saved tracking': 'مراجعة هدف تتبّع محفوظ',
  'Annotation timing': 'توقيت العلامة',
  'Annotation properties': 'خصائص العلامة',
  'Annotation position and size': 'موقع العلامة وحجمها',
  'Delete annotation': 'حذف العلامة',
  'Enter a positive size.': 'أدخل حجمًا أكبر من صفر.',
  'Position is measured in source video pixels.':
      'الموقع بوحدات بكسل الفيديو الأصلي.',
  'Position is measured in the tracking target anchor. It follows the saved tracking path.':
      'الموقع بالنسبة إلى نقطة تثبيت الهدف، ويتحرك مع مسار التتبّع المحفوظ.',

  'Drawing duration (s)': 'مدة رسم العلامة (ث)',
  'Enter a non-negative duration.': 'أدخل مدة صحيحة لا تقل عن صفر.',
  'Enter a positive drawing duration.': 'أدخل مدة رسم صحيحة أكبر من صفر.',
  'The annotation or video changed. Reopen its properties.':
      'تغيّرت العلامة أو الفيديو. افتح خصائصها من جديد.',
  'Timing changes are applied together. Cancel keeps the document unchanged.':
      'تُطبّق تغييرات التوقيت معًا. الإلغاء يحافظ على المستند دون تعديل.',
  'Video could not be prepared.': 'تعذّر تجهيز الفيديو.',
  'Pause the video successfully before editing audio.':
      'أوقف الفيديو بنجاح قبل تعديل الصوت.',
  'Pause the video successfully before exporting.':
      'أوقف الفيديو بنجاح قبل التصدير.',
  'Export MP4': 'تصدير MP4',
  'Cancelling export…': 'إلغاء التصدير…',
  'Video saved.': 'تم حفظ الفيديو.',
  'Export cancelled.': 'تم إلغاء التصدير.',
  'Video export could not be completed.': 'تعذّر إكمال تصدير الفيديو.',
  'The video was saved, but temporary resources could not be released.':
      'تم حفظ الفيديو، لكن تعذّر تنظيف الموارد المؤقتة.',
  'Review annotation timing conflicts before exporting.':
      'راجع تعارضات توقيت العلامات قبل التصدير.',
  'Previous video frame': 'فريم الفيديو السابق',
  'Next video frame': 'فريم الفيديو التالي',
  'Video position': 'موضع الفيديو',
  'After drawing': 'بعد اكتمال الرسم',
  'Exit {start}s → {end}s': 'الاختفاء من {start} ث إلى {end} ث',
  'Element behavior': 'سلوك العنصر',
  'Keep visible': 'يبقى ظاهرًا',
  'Disappear after drawing': 'اختفاء بعد الرسم',
  'Keep visible after drawing (s)': 'يبقى ظاهرًا بعد اكتمال الرسم لمدة (ث)',
  'Exit animation': 'حركة الاختفاء',
  'Fade out': 'تلاشي',
  'Shrink out': 'انكماش خفيف',
  'Slide out': 'انزلاق',
  'Exit direction': 'اتجاه الاختفاء',
  'Left': 'يسار',
  'Right': 'يمين',
  'Up': 'أعلى',
  'Down': 'أسفل',
  'Exit duration (s)': 'مدة حركة الاختفاء (ث)',
  'Exit starts after drawing completes and the chosen hold. Scene and audio timing stay unchanged.': 'يبدأ الاختفاء بعد اكتمال الرسم ومدة البقاء المحددة. لا يغيّر توقيت المشهد أو الصوت.',
  'Hold must be 0–3600 seconds; exit duration must be 0–10 seconds.':
      'مدة البقاء من ٠ إلى ٣٦٠٠ ثانية، ومدة الاختفاء من ٠ إلى ١٠ ثوانٍ.',
  'Preparing preview…': 'تجهيز المعاينة…',
  'Preview exit': 'معاينة الاختفاء',
  'Preview could not be prepared. Retry or reopen this draft.':
      'تعذّر تجهيز المعاينة. أعد المحاولة أو افتح الإعدادات من جديد.',
  'The scene changed. Reopen this draft before applying.':
      'تغيّر المشهد. افتح الإعدادات من جديد قبل التطبيق.',
  'Preview time {time}s': 'وقت المعاينة {time} ث',
  'Exit exceeds the scene end. Increase scene hold or shorten this behavior to see the full exit.': 'الاختفاء يتجاوز نهاية المشهد. زِد مدة بقاء المشهد أو قلّل مدة هذا السلوك لمشاهدة الاختفاء كاملًا.',
  'Applies to selected unlocked elements. Cancel leaves the project unchanged.':
      'يطبّق على العناصر المحددة غير المقفلة. الإلغاء لا يغيّر المشروع.',
  'Draw {duration}s · wait {delay}s': 'رسم {duration} ث · تأخير {delay} ث',
  'Enlarge element': 'تكبير العنصر',
  'Show on board': 'إظهار على اللوحة',
  'Select an element to inspect.': 'حدد عنصرًا لعرض خصائصه',
  'Batch edit': 'تعديل جماعي',
  'Element properties': 'خصائص العنصر',
  'Inspect one element': 'فحص عنصر من التحديد',
  'Entire selection': 'التحديد بالكامل',
  'Timing': 'التوقيت',
  'Position': 'الموضع',
  'Preview element drawing': 'معاينة رسم العنصر',
  'This artwork keeps its original appearance.':
      'هذا الرسم يحتفظ بمظهره الأصلي',
  'Starts at {time}': 'يبدأ عند {time}',
  'Mixed values': 'قيم مختلفة',
  'Inspect one element to edit its appearance.':
      'اختر عنصرًا من التحديد لتعديل مظهره',
  'Add offset': 'زيادة أو تقليل القيمة',
  'Set value': 'تعيين قيمة موحّدة',
  'Adjustment': 'مقدار التغيير',
  'Enter a finite number.': 'أدخل رقمًا صالحًا',
  'Enter a valid drawing position.': 'أدخل رقمًا صحيحًا ضمن ترتيب العناصر',
  'More layer actions': 'إجراءات أخرى للطبقات',
  'Apply to selection': 'تطبيق على التحديد',
  'Only selected elements change.': 'التغييرات تطبّق على العناصر المحددة فقط',
  'Choose a destination.': 'اختر مكان النقل',
  'Move {count} elements': 'نقل {count} عناصر',
  'Choose a destination. Internal order is preserved.':
      'اختر موضعًا جديدًا مع الحفاظ على ترتيبها الداخلي',
  'Relative to an element': 'بالنسبة لعنصر',
  'Position in order': 'موضع في الترتيب',
  'Reference element': 'العنصر المرجعي',
  'Search by name or thumbnail…': 'ابحث بالاسم أو الصورة…',
  'New position': 'الموضع الجديد',
  'Draw before element': 'يرسم قبل العنصر',
  'Draw after element': 'يرسم بعد العنصر',
  'Drawing position': 'الموضع في ترتيب الرسم',
  'Draw first': 'يرسم أولًا',
  'Draw last': 'يرسم أخيرًا',
  'Drawing order preview': 'معاينة ترتيب الرسم',
  'Reordering changes drawing timing and overlap.':
      'تغيير الترتيب يغيّر توقيت الرسم والتراكب',
  'Apply move': 'تطبيق النقل',
  'Filter layers': 'تصفية الطبقات',
  'All layers': 'كل الطبقات',
  'Selected layers only': 'الطبقات المحددة فقط',
  'Search elements…': 'ابحث عن عنصر…',
  'Top layers draw last.': 'الأعلى يُرسم أخيرًا',
  'Clear filters to drag layers.': 'ألغِ التصفية لسحب الطبقات',
  'Move selection': 'نقل التحديد',
  "Video format": "تنسيق الفيديو",
  "Size": "المقاس",
  "Editing & audio": "المونتاج والصوت",
  "Set up your video and board appearance before export.":
      "اضبط الفيديو ومظهر اللوحة قبل التصدير",
  "Video and board": "الفيديو واللوحة",
  "Drawing and pen": "الرسم والقلم",
  "Watermark": "العلامة المائية",
  "Project name": "اسم المشروع",
  "Board preview": "معاينة اللوحة",
  "Board background": "خلفية اللوحة",
  "Changes appear here before applying.": "تظهر التغييرات هنا قبل تطبيقها",
  "Resolution": "الدقة",
  "Frames": "الإطارات",
  "Background": "الخلفية",
  "Save changes": "حفظ التغييرات",
  "Restore defaults": "استعادة الافتراضي",
  "Landscape": "أفقي",
  "Portrait": "عمودي",
  "Custom size": "مقاس مخصص",
  "View all": "عرض الكل",
  "Paper": "ورقية",
  "Frame rate": "معدل الإطارات",
  "Resolution changes keep drawing coordinates.":
      "تغيير المقاس يحافظ على إحداثيات الرسم",
  "Project settings changed. Reopen this dialog to review the latest values.":
      "تغيّرت إعدادات المشروع. أعد فتح النافذة لمراجعة القيم الحالية.",
  "Even dimensions: 64–8192; max 33.5 MP":
      "أبعاد زوجية: 64–8192؛ أقصى مساحة 33.5 ميجابكسل",
  "Use HH:MM:SS:FF within the selected rate":
      "استخدم HH:MM:SS:FF ضمن معدل الإطارات المختار",
  "Choose ProRes 4444 or 4444 XQ for transparency.":
      "اختار ProRes 4444 أو 4444 XQ للشفافية.",
  "MOV codec": "ترميز MOV",
  "Audio channels": "قنوات الصوت",
  "Audio sample rate": "معدل عينات الصوت",
  "Mono": "أحادي",
  "Stereo": "ستيريو",
  "Starting timecode · NDF · MOV": "تايم كود MOV الابتدائي · NDF",
  "MOV: Rec.709 SDR · MP4: H.264. ProRes does not add HDR or source bit depth.": "MOV: Rec.709 SDR · MP4: H.264. اختيار ProRes لا يضيف HDR أو عمق ألوان للمصدر.",
  "Progressive, square pixels. Interlaced, anamorphic, HDR, 360° and stereoscopic projects are not supported.": "فيديو تدريجي وبكسلات مربعة. المتداخل والأنامورفيك وHDR و360° والمجسّم غير مدعومة.",
  "Keep narration at a consistent listening level across scenes.":
      "وحّد مستوى سماع التعليق الصوتي بين المشاهد.",
  "Choose recordings": "اختر التسجيلات",
  "Selected: {count} of {total}": "المحدد: {count} من {total}",
  "Choose the listening level": "اختر مستوى الصوت",
  "Use a target level, or match a recording that already sounds right.":
      "اختر مستوى مستهدفًا، أو طابق تسجيلًا مستواه مناسب لك.",
  "Match narration to": "مطابقة التعليق الصوتي مع",
  "Set a target level": "تحديد مستوى مستهدف",
  "LUFS measures listening loudness. More negative values are quieter; -16 is the starting target.": "يقيس LUFS مستوى الصوت المسموع؛ القيم الأكثر سالبًا أهدأ. المستوى الافتراضي هو ‎-16.",
  "The reference recording sets the level. It is only changed if selected.":
      "التسجيل المرجعي يحدد المستوى؛ لا يتغير إلا إذا حددته ضمن التسجيلات.",
  "Listen and review": "استمع وراجع",
  "After measuring, compare the original and prepared audio in the recording list.":
      "بعد القياس، قارن الصوت الأصلي والمجهز من قائمة التسجيلات.",
  "Prepared changes: {changed} · Kept unchanged: {unchanged}":
      "مقاطع ستتغير: {changed} · مقاطع ستبقى كما هي: {unchanged}",
  "What changes and what stays?": "ما الذي يتغير وما الذي يبقى؟",
  "Only selected narration is leveled. Music, pencil audio, timing and trims are preserved.": "تُسوّى التسجيلات المحددة فقط، وتبقى الموسيقى وصوت القلم والتوقيت والقص كما هي.",
  "Preparing audio. You can cancel without changing the project.":
      "جارٍ تجهيز الصوت. يمكنك الإلغاء دون تغيير المشروع.",
  "Select at least one recording to continue.":
      "حدّد تسجيلًا واحدًا على الأقل للمتابعة.",
  "Measure the selected recordings to preview the changes.":
      "اضغط «قياس وتجهيز مستوى الصوت» لمعاينة التغييرات.",
  "Listen to the comparison, then confirm your review to apply.": "استمع للمقارنة، ثم فعّل «راجعت مستويات المقاطع المحددة بالصوت» لتطبيق التغييرات.",
  "Ready to apply. You can undo all changes in one step.":
      "جاهز للتطبيق؛ يمكنك التراجع عن جميع التغييرات بخطوة واحدة.",

  "No measurable loudness; recording retained.":
      "تعذر قياس ارتفاع الصوت؛ تم الاحتفاظ بالتسجيل كما هو.",

  "Match added narration to a target level or a reference recording.":
      "وحّد مستوى التعليق المضاف باستخدام مستوى محدد أو تسجيل مرجعي.",
  "Unify narration loudness": "توحيد مستوى التعليق الصوتي",
  "Select narration across scenes, choose a target or reference, then review before applying. Music and pencil audio are unchanged.": "حدّد التعليقات الصوتية عبر المشاهد، واختر مستوى مستهدفًا أو مقطعًا مرجعيًا، ثم راجع قبل التطبيق. لا يتغير صوت الموسيقى أو القلم.",
  "Loudness reference": "المقطع المرجعي لمستوى الصوت",
  "Custom target": "مستوى مستهدف مخصص",
  "Target loudness (LUFS)": "ارتفاع الصوت المستهدف (LUFS)",
  "Choose a target between -30 and -10 LUFS.":
      "اختر مستوى بين ‎-30 و‎-10 LUFS.",
  "Select all narration clips": "تحديد جميع مقاطع التعليق الصوتي",
  "This project has no narration clips.":
      "لا يحتوي المشروع على مقاطع تعليق صوتي.",
  "Silent or muted recording retained.":
      "تم الإبقاء على المقطع الصامت أو المكتوم كما هو.",
  "Target not reached safely.": "تعذر الوصول إلى المستوى المستهدف بأمان.",
  "Leveled audio prepared.": "تم تجهيز الصوت بالمستوى المطلوب.",
  "Already at target; unchanged.":
      "المقطع عند المستوى المطلوب بالفعل؛ لم يتغير.",
  "Listen before": "استماع قبل التسوية",
  "Listen after": "استماع بعد التسوية",
  "Measure and prepare loudness": "قياس وتجهيز مستوى الصوت",
  "Original recordings are preserved. Lossless prepared audio increases project size. Clips within 0.5 LU of the target remain unchanged when their peaks are safe.": "تُحفظ التسجيلات الأصلية. تزيد النسخة المعالجة دون فقد من حجم المشروع. لا تتغير المقاطع القريبة من الهدف بفارق لا يتجاوز ‎0.5 LU إذا كانت قممها آمنة.",
  "I reviewed the selected audio levels.":
      "راجعت مستويات المقاطع المحددة بالصوت.",
  "The project changed. Reopen loudness leveling.":
      "تغير المشروع. افتح توحيد مستوى الصوت مجددًا.",
  "Invalid loudness draft.": "مسودة توحيد مستوى الصوت غير صالحة.",
  "Unable to process recording.": "تعذرت معالجة التسجيل.",
  "Unable to measure recording loudness.": "تعذر قياس ارتفاع صوت التسجيل.",
  "Choose an audible reference between -30 and -10 LUFS.":
      "اختر مقطعًا مرجعيًا مسموعًا بين ‎-30 و‎-10 LUFS.",
  "Selected audio exceeds the lossless leveling limit.":
      "تجاوز الصوت المحدد حد حجم المعالجة دون فقد.",
  "Recording is too large for lossless leveling.":
      "التسجيل أكبر من الحد المسموح للمعالجة دون فقد.",
  "Some recordings could not reach the target safely. Review or deselect them.": "تعذر وصول بعض المقاطع إلى المستوى المستهدف بأمان. راجعها أو ألغِ تحديدها.",
  "Loudness processing is unavailable on this platform.":
      "معالجة ارتفاع الصوت غير متاحة على هذه المنصة.",

  'Pen refinement was unavailable; review the proposed accents.':
      'تعذّر تحسين تأكيدات القلم؛ راجع المقترحات المتاحة.',
  'Short pointer': 'سهم إشارة قصير',
  'A safer pen shape was chosen to avoid nearby artwork.':
      'اختير شكل تأكيد أكثر ملاءمة لتجنّب الرسومات المجاورة.',
  'New pen accents: {count}. Existing marks are retained. The hand appears during drawing, using Project Settings.': 'تأكيدات قلم جديدة: {count}. العلامات الحالية محفوظة. تظهر اليد أثناء الرسم وفق إعدادات المشروع.',
  'A locked element must keep its timing and appearance.':
      'العنصر المقفل يجب أن يحتفظ بتوقيته وشكله. افتح قفله في المحرر أولًا.',
  'Local speech analysis requires a Mac with Apple Silicon.':
      'تحليل الصوت المحلي يتطلب جهاز Mac بمعالج Apple Silicon.',
  "Invalid synchronization input.":
      "أدخل قيمة مزامنة صحيحة ضمن الحدود المسموحة.",
  "Invalid speech engine.": "محرك تحليل الصوت غير صالح.",
  "Optional emphasis omitted because it overlaps artwork.":
      "استُبعد تأكيد اختياري لأنه يتداخل مع الرسم.",
  "Synchronize scene with narration": "مزامنة المشهد مع التعليق الصوتي",
  "Analyze narration to prepare an editable preview.":
      "حلّل التعليق الصوتي لتجهيز معاينة قابلة للتعديل.",
  "Narration is analyzed locally. Scene artwork and text are sent to the existing Script Studio connection for semantic linking.": "يُحلّل الصوت محليًا. تُرسل صورة المشهد ونصوصه إلى اتصال استوديو السكريبت الحالي لربط الكلام بالعناصر.",
  "Add narration": "إضافة تعليق صوتي",
  "Import script": "استيراد السكريبت",
  "Narration script (optional)": "سكريبت التعليق الصوتي (اختياري)",
  "The recording is the timing authority.":
      "التسجيل هو المرجع المعتمد للتوقيت.",
  "Speech language": "لغة التسجيل",
  "Detect automatically": "تحديد تلقائي",
  "Allow reviewed semantic drawing order":
      "السماح بترتيب الرسم وفق المعنى بعد المراجعة",
  "Drawing order also changes layer compositing. Review overlapping artwork.":
      "ترتيب الرسم يؤثر أيضًا على تراكب الطبقات. راجع الرسومات المتداخلة.",
  "Pin all existing element timings": "تثبيت توقيتات جميع العناصر الحالية",
  "Download local speech model (547 MB)":
      "تنزيل نموذج تحليل الصوت المحلي (٥٤٧ ميجابايت)",
  "Analyze and synchronize": "تحليل ومزامنة",
  "Cancel analysis": "إلغاء التحليل",
  "Recognized speech and timing": "الكلام المستخرج وتوقيته",
  "Select elements to resynchronize only that part. Edited values are pinned automatically.": "حدّد العناصر لإعادة مزامنة هذا الجزء فقط. تُثبّت القيم المعدّلة تلقائيًا.",
  "Resynchronize scene": "إعادة مزامنة المشهد",
  "Resynchronize selection": "إعادة مزامنة التحديد",
  "I reviewed the narration, timing and emphasis preview.":
      "راجعت معاينة الصوت والتوقيت والتأكيدات.",
  "Pen emphasis": "تأكيد بالقلم",
  "Pin start": "تثبيت البداية",
  "Pin duration": "تثبيت المدة",
  "Pin emphasis": "تثبيت التأكيد",
  "Emphasis": "التأكيد",
  "Card corners": "تحديد زوايا البطاقة",
  "First spoken word": "أول كلمة مرتبطة",
  "Last spoken word": "آخر كلمة مرتبطة",
  "Start (s)": "البداية (ث)",
  "Invalid speech timing.": "توقيت الكلمات غير صالح.",
  "Invalid scene synchronization plan.": "خطة مزامنة المشهد غير صالحة.",
  "Link this element to a spoken phrase.": "اربط هذا العنصر بعبارة في التسجيل.",
  "Connector dependencies cannot be scheduled.":
      "يتعذر ترتيب العناصر المتصلة. راجع روابط الأسهم.",
  "Draw the connector after both connected elements.":
      "ارسم السهم بعد اكتمال العنصرين المتصلين به.",
  "A pinned time conflicts with its connected elements.":
      "التوقيت المثبّت يتعارض مع العناصر المتصلة.",
  "A pinned time overlaps another pen movement.":
      "التوقيت المثبّت يتداخل مع حركة قلم أخرى.",
  "Direct appearance proposed because drawing time is limited.":
      "اقتراح ظهور مباشر لأن وقت الرسم المتاح محدود.",
  "This element starts too late for its spoken phrase.":
      "بداية العنصر متأخرة عن العبارة المرتبطة به.",
  "Drawing extends beyond its spoken phrase.":
      "مدة الرسم تتجاوز العبارة المرتبطة به.",
  "Review the speech-to-element link.": "راجع ربط الكلام بهذا العنصر.",
  "A pinned emphasis conflicts with the available time.":
      "التأكيد المثبّت يتعارض مع الوقت المتاح.",
  "Optional emphasis omitted to preserve speech synchronization.":
      "استُبعد تأكيد اختياري للحفاظ على ارتباط الرسم بالكلام.",
  "The pen movements exceed the narration.":
      "حركات القلم تتجاوز مدة التعليق الصوتي.",
  "Resolve synchronization conflicts before applying.":
      "عالج تعارضات المزامنة قبل التطبيق.",
  "An emphasis overlaps nearby artwork.": "التأكيد يتداخل مع رسومات مجاورة.",
  "Local speech analysis requires macOS.": "تحليل الصوت المحلي يتطلب macOS.",
  "Speech analysis is busy.": "تحليل الصوت مشغول حاليًا.",
  "Could not download the speech model.": "تعذّر تنزيل نموذج تحليل الصوت.",
  "Speech analysis cancelled.": "أُلغي تحليل الصوت.",
  "Invalid speech model.": "نموذج تحليل الصوت غير صالح.",
  "Invalid speech language.": "لغة التسجيل غير صالحة.",
  "Download the local speech model first.":
      "نزّل نموذج تحليل الصوت المحلي أولًا.",
  "Could not analyze the recording.": "تعذّر تحليل التسجيل.",
  "Sign in to Script Studio before synchronizing.":
      "سجّل الدخول إلى استوديو السكريبت قبل المزامنة.",
  "Scene synchronization requires visual analysis.":
      "مزامنة المشهد تتطلب تحليلًا بصريًا.",
  "The scene changed. Reopen synchronization to review the current scene.":
      "تغيّر المشهد. افتح المزامنة من جديد لمراجعة المشهد الحالي.",
  "Downloading the local speech model": "تنزيل نموذج تحليل الصوت المحلي",
  "Preparing narration": "تجهيز التعليق الصوتي",
  "Analyzing narration": "تحليل التعليق الصوتي",
  "Understanding the scene": "فهم عناصر المشهد",
  "Preparing synchronization": "تجهيز المزامنة",
  "Choose a narration recording.": "اختر تسجيل التعليق الصوتي.",
  "Could not synchronize the scene.": "تعذّرت مزامنة المشهد.",
  "Only one emphasis is allowed for this point.":
      "استخدم تأكيدًا واحدًا فقط لهذه النقطة.",
  "Emphasis must follow the completed target.":
      "التأكيد يجب أن يبدأ بعد اكتمال الجزء المستهدف.",
  "Script is too large.": "السكريبت أكبر من الحد المسموح.",
  "Could not read the script.": "تعذّرت قراءة السكريبت.",
  "Audio is too large.": "الصوت أكبر من الحد المسموح.",
  'Choose one or more destinations.': 'اختر منصة واحدة أو أكثر.',
  'Export your project': 'تصدير مشروعك',
  'Unavailable on this platform.': 'غير متاح على هذا النظام.',
  '{rate} fps': '{rate} إطار/ث',
  "Platforms": "للمنصات",
  "Editing and files": "للمونتاج والملفات",
  "Where will you publish?": "هتنشر فين؟",
  "YouTube video": "فيديو YouTube",
  "YouTube Shorts": "YouTube Shorts",
  "Instagram Reels": "Instagram Reels",
  "Facebook Reels": "Facebook Reels",
  "TikTok video": "فيديو TikTok",
  "Recommended delivery settings. Your original project stays unchanged.":
      "إعدادات إخراج موصى بها. مشروعك الأصلي لا يتغيّر.",
  "Publishing limits depend on the account and upload method.":
      "حدود النشر تعتمد على الحساب وطريقة الرفع.",
  "Delivery details": "تفاصيل الإخراج",
  "Guidelines": "الإرشادات الرسمية",
  "Matching compositions are prepared once. Identical delivery settings share one file.": "المقاسات المتطابقة تُجهّز مرة واحدة، وإعدادات الإخراج المتطابقة تشترك في ملف واحد.",
  "Files are saved locally. Nothing is uploaded to a platform.":
      "تُحفظ الملفات على جهازك. لا يتم رفع أي شيء إلى المنصات.",
  "Prepare required compositions": "تجهيز المقاسات المطلوبة",
  "Prepare and approve composition": "تجهيز التوزيع واعتماده",
  "Export files ({count})": "تصدير الملفات ({count})",
  "Platform MP4 cannot preserve transparency. Use editing files.":
      "MP4 للمنصات لا يحفظ الشفافية. استخدم تبويب المونتاج والملفات.",
  "YouTube Shorts must be at most three minutes. Choose YouTube video or shorten a copy of the project.": "YouTube Shorts لا يتجاوز ثلاث دقائق. اختر فيديو YouTube أو اختصر نسخة من المشروع.",
  "Prepare and approve the required compositions first.":
      "جهّز التوزيعات المطلوبة واعتمدها أولًا.",
  "Choose at least one destination.": "اختر وجهة واحدة على الأقل.",
  "Up to {minutes} minutes": "حتى {minutes} دقائق",

  'Output name': 'اسم نسخة الإخراج',
  'Enter a valid output name.': 'أدخل اسمًا صالحًا لنسخة الإخراج.',
  'Camera movements must connect smoothly.':
      'يجب أن تتصل حركات الكاميرا بسلاسة.',
  'Open larger preview': 'فتح معاينة أكبر',
  'Composition guidance (optional)': 'توجيهات التوزيع (اختياري)',
  'For example: keep the title together and center the diagram.':
      'مثلًا: حافظ على تماسك العنوان ووسّط الرسم.',
  'Export multiple versions': 'تصدير عدة نسخ',
  'Original': 'الأصل',
  'A camera move focuses on artwork before it appears.':
      'حركة الكاميرا تركز على رسم قبل ظهوره.',
  "Output version": "نسخة الإخراج",
  "Original composition ✓": "التوزيع الأصلي ✓",
  "Ready": "جاهزة",
  "Needs updating": "تحتاج تحديثًا",
  "Prepare another size": "تجهيز مقاس آخر",
  "Review or update output": "مراجعة نسخة الإخراج أو تحديثها",
  "Remove output version": "إزالة نسخة الإخراج",
  "Prepare output version": "تجهيز نسخة إخراج",
  "Smart preparation": "تجهيز ذكي",
  "Fit intact artwork": "احتواء الرسم كاملًا",
  "Preparing scene {count}": "جارٍ تجهيز المشهد {count}",
  "Approve output version": "اعتماد نسخة الإخراج",
  "Artwork and audio are shared. This version only changes the composition. Review every scene before approval.": "الرسم والصوت مشتركان مع الأصل. هذه النسخة تغيّر التكوين فقط. راجع كل المشاهد قبل الاعتماد.",
  "I reviewed the composition, lettering and relationships in every scene.":
      "راجعت التوزيع والكتابة والعلاقات بين العناصر في كل المشاهد.",
  "This output needs updating. The source project changed.":
      "تحتاج هذه النسخة إلى تحديث؛ تغير المشروع الأصلي.",
  "Invalid output dimensions.": "أبعاد الإخراج غير صالحة.",
  "The output must retain every scene exactly once.":
      "يجب الحفاظ على كل المشاهد دون حذف أو تكرار.",
  "The output must retain every element exactly once.":
      "يجب الحفاظ على كل العناصر دون حذف أو تكرار.",
  "Invalid element placement.": "موضع العنصر غير صالح.",
  "Some artwork lies outside the output frame.":
      "بعض عناصر الرسم خارج كادر الإخراج.",
  "Keep grouped artwork together.": "حافظ على تماسك عناصر المجموعة.",
  "This scene has manual camera movement. Keep its layout together or review its camera first.": "هذا المشهد يحتوي على كاميرا يدوية. حافظ على تماسك توزيعه أو راجع الكاميرا أولًا.",
  "Manual camera movement must be preserved.":
      "يجب الحفاظ على حركة الكاميرا اليدوية.",
  "Camera timing must stay inside the original scene.":
      "يجب أن تبقى حركة الكاميرا ضمن مدة المشهد الأصلية.",
  "Camera framing must stay inside the output.":
      "يجب أن يبقى كادر الكاميرا داخل مساحة الإخراج.",
  "Visual planning is unavailable.": "التخطيط البصري غير متاح.",
  "Could not prepare this output.": "تعذر تجهيز نسخة الإخراج.",
  "Smart preparation failed. Your saved versions are unchanged. Retry or fit intact artwork.": "تعذر التجهيز الذكي. النسخ المحفوظة لم تتغير. أعد المحاولة أو اختر احتواء الرسم كاملًا.",
  'Up to {count} clips and {size} MB per scene.':
      'حتى {count} مقطعًا و{size} ميجابايت لكل مشهد.',
  "{time} seconds": "{time} ثانية",
  "Edit audio": "تعديل الصوت",
  "Save trim": "حفظ القص",
  "Reset trim": "إعادة ضبط القص",
  "Preview original audio": "معاينة الصوت الأصلي",
  "Audio playhead": "مؤشر تشغيل الصوت",
  "Playhead: {time}s": "مؤشر التشغيل: {time} ث",
  "Kept duration: {duration}s": "مدة الجزء المحفوظ: {duration} ث",
  "Drag the trim handles to keep a range. Move the playhead to audition any point.": "اسحب مقبضي القص لتحديد الجزء المحفوظ، وحرّك مؤشر التشغيل لمعاينة أي نقطة.",
  "Replace audio": "استبدال الصوت",
  "Reorder audio clips": "ترتيب مقاطع الصوت",
  "Choose one or more recordings to add to this scene.":
      "اختر تسجيلًا واحدًا أو أكثر لإضافته إلى هذا المشهد.",
  "Scene audio clips": "مقاطع صوت المشهد",
  "Manage scene audio clips": "إدارة مقاطع صوت المشهد",
  "Add audio clips": "إضافة مقاطع صوت",
  "Add recordings, review their order, then apply once. Changes remain a draft until applied.": "أضف التسجيلات وراجع ترتيبها ثم طبّق التغييرات. تظل التعديلات مسودة حتى التطبيق.",
  "Arrange clips consecutively": "ترتيب المقاطع بالتتابع",
  "Starts at {start}s · duration {duration}s":
      "البداية {start}ث · المدة {duration}ث",
  "Start in scene (seconds)": "البداية داخل المشهد (ثوانٍ)",
  "Extend the scene hold to fit audio": "إطالة بقاء المشهد ليستوعب الصوت",
  "Audio import failed: {files}": "تعذر استيراد الصوت: {files}",
  "Unable to import audio.": "تعذر استيراد الصوت.",
  "Too many audio clips.": "عدد مقاطع الصوت يتجاوز الحد المسموح.",
  "Invalid audio timing.": "توقيت الصوت غير صالح.",
  "Voiceover clips cannot overlap.": "لا يمكن تداخل مقاطع التعليق الصوتي.",
  "Audio is still loading.": "جارٍ تحميل الصوت.",
  "The scene changed. Reopen audio editing.":
      "تغيّر المشهد. افتح تحرير الصوت من جديد.",
  "Audio exceeds the scene. Extend the scene hold or adjust timing.":
      "الصوت يتجاوز مدة المشهد. أطِل بقاء المشهد أو عدّل توقيت الصوت.",

  '{seconds}s': '{seconds}ث',
  'Review repaired scene': 'مراجعة المشهد بعد الإصلاح',
  'Mark entire element': 'تحديد العنصر كاملًا',
  'Describe each marked element before batch generation.':
      'اكتب وصفًا لكل عنصر محدد قبل توليد المجموعة.',
  'Allow replacing existing pixels inside this area':
      'السماح باستبدال البكسلات الأصلية داخل المنطقة المحددة',
  'Use for damaged cut edges. Pixels outside the marked area remain protected. Review again after changing this option.': 'استخدمه لحواف القص التالفة. البكسلات خارج المنطقة محمية دائمًا. راجع النتيجة مجددًا بعد تغيير هذا الاختيار.',
  'Generate all marked proposals': 'توليد اقتراحات لكل المناطق المحددة',
  "Could not open artwork completion. Try again.":
      "تعذّر فتح استكمال العناصر. حاول مرة أخرى.",
  "Complete selected artwork with AI":
      "استكمال العناصر المحددة بالذكاء الاصطناعي",
  "Mark transparent missing areas and describe the missing part. Existing pixels are protected by default. Hidden details are inferred; review each proposal before applying.": "حدّد المناطق الشفافة الناقصة وصف الجزء المطلوب. البكسلات الأصلية محمية افتراضيًا. التفاصيل المخفية تقديرية؛ راجع كل اقتراح قبل التطبيق.",
  "Original · drag to mark the repair area":
      "الأصل · اسحب لتحديد منطقة الإصلاح",
  "Proposed drawing · inspect before approval":
      "الرسم المقترح · راجعه قبل الاعتماد",
  "Describe the missing part": "صف الجزء الناقص",
  "I reviewed and approve this element": "راجعت هذا العنصر وأعتمد نتيجته",
  "Generate repair proposal": "توليد اقتراح إصلاح",
  "Apply approved repairs": "تطبيق الإصلاحات المعتمدة",
  "The project changed. Reopen artwork completion.":
      "تغيّر المشروع. افتح استكمال العناصر من جديد.",
  "Select visible, unlocked reference images only.":
      "حدّد صورًا مرجعية ظاهرة وغير مقفلة فقط، بحد أقصى ثمانية عناصر.",
  "Unable to prepare a safe repair. Original artwork is unchanged.":
      "تعذر تجهيز إصلاح آمن. الرسم الأصلي لم يتغير.",

  'Your ideas start with a line': 'أفكارك تبدأ بخط',
  'Your ideas {highlight}': 'أفكارك {highlight}',
  'start with a line': 'تبدأ بخط',
  'Turn your ideas into a drawn video': 'حوّل أفكارك إلى فيديو مرسوم',
  'Continue where you left off': 'تابع من حيث توقفت',
  'Restore': 'استعادة',
  'Search projects': 'البحث في المشاريع…',
  'No matching projects': 'لا توجد مشاريع مطابقة للبحث',

  'Startup sound': 'صوت الافتتاح',
  'Preparing drawing space…': 'نجهّز مساحة الرسم…',
  'Unable to prepare drawing space': 'تعذر تجهيز مساحة الرسم',
  'Drawing order contains duplicate elements.':
      'لا يمكن ترتيب عناصر بمعرّفات مكررة.',
  'Drawing order': 'ترتيب الرسم',
  'Order whole scene': 'ترتيب المشهد كاملًا',
  'Order selection': 'ترتيب التحديد',
  'Remaining elements: {count}': 'العناصر المتبقية: {count}',
  'Undo last choice': 'تراجع عن آخر اختيار',
  'Restart order': 'إعادة البدء',
  'Selected elements keep their slots; clicks change their order within those slots.':
      'تحتفظ العناصر المحددة بخاناتها؛ النقر يغيّر ترتيبها داخل هذه الخانات.',
  'Clicked elements draw first; the remaining elements keep their relative order.':
      'تُرسم العناصر التي تنقرها أولًا؛ والبقية تحتفظ بترتيبها النسبي.',
  'Visible group members keep their relative order; hidden elements keep their positions.': 'أعضاء الجروب الظاهرون يحتفظون بترتيبهم النسبي؛ والمخفيون يحتفظون بمواضعهم.',
  'Drawing order {order}: {name}': 'ترتيب الرسم {order}: {name}',
  'Drawing order changed. Start again.':
      'تغيّر المشهد أو ترتيب الرسم. ابدأ من جديد.',
  'Drawing order requires unique graphic IDs.':
      'لا يمكن ترتيب عناصر بمعرّفات مكررة.',

  'This text changed or was removed. Reopen it to edit the latest version.':
      'تم تغيير هذا النص أو حذفه. افتحه مجددًا لتعديل النسخة الحالية.',
  'Display and playback range': 'نطاق العرض والتشغيل',
  'Play project': 'تشغيل المشروع',
  'Play scene': 'تشغيل المشهد',
  'Preview selection': 'معاينة التحديد',
  'Camera edit discarded because the project changed.':
      'أُلغي تعديل الكاميرا لأن المشروع تغيّر. افتح المحرر مجددًا.',
  'Enable camera movement': 'تفعيل حركة الكاميرا',
  'Back to library': 'العودة للمكتبة',
  'Focus on elements': 'تركيز على عناصر',
  'Free movement': 'حركة حرة',
  'Advanced': 'إعدادات متقدمة',
  'Enabled': 'مفعّل',
  'Camera times are relative to the current scene.':
      'توقيت الكاميرا محسوب من بداية المشهد الحالي.',
  'Framing preview shows completed artwork. Scene playback keeps the drawing timing.':
      'معاينة الكادر تعرض الرسم مكتملًا. تشغيل المشهد يحافظ على توقيت الرسم.',
  'Start frame': 'إطار البداية',
  'End frame': 'إطار النهاية',
  'Use current view': 'استخدام العرض الحالي',
  'Movement duration (s)': 'مدة الحركة (ث)',
  'Return to previous view': 'العودة للوضع السابق',
  'Preview movement': 'معاينة الحركة',
  'Save movement': 'حفظ الحركة',
  'Delete movement': 'حذف الحركة',
  'Add camera movement': 'إضافة حركة كاميرا',
  'Show playhead': 'الانتقال لمؤشر التشغيل',
  'Displayed period': 'الفترة المعروضة',
  'Loop range': 'تكرار النطاق',
  'Adjust preview range': 'تعديل نطاق المعاينة',
  'Project': 'المشروع',
  'Scene': 'المشهد',
  'Selection': 'التحديد',
  'Fit project': 'المشروع كاملًا',
  'Fit current scene': 'المشهد الحالي',
  'Fit selection': 'التحديد',
  'Timeline view': 'عرض الزمن',
  'Visible time': 'الفترة الظاهرة',
  'Resize timeline': 'تغيير ارتفاع المسارات',
  'Drag to resize · arrow keys when focused':
      'اسحب لتغيير الارتفاع · استخدم الأسهم عند التحديد',
  'Time': 'الزمن',
  'Voiceover': 'التعليق الصوتي',
  'Camera': 'الكاميرا',
  'Scenes': 'المشاهد',
  'Drawing sound': 'صوت الرسم',
  'Background music': 'الموسيقى الخلفية',
  'Show in layers': 'إظهار في الطبقات',
  'Focus on selection': 'تركيز على التحديد',
  'Space around selection': 'المساحة حول التحديد',
  'Update framing from elements': 'تحديث الكادر من العناصر',
  'Missing focus targets': 'أهداف التركيز غير موجودة',
  'Some focus targets are missing. Saved framing is preserved.':
      'بعض أهداف التركيز غير موجودة. الكادر المحفوظ لم يتغير.',
  'Hidden targets are excluded when updating framing.':
      'العناصر المخفية لا تدخل في تحديث الكادر.',
  'No visible focus targets remain. Saved motion can still play or be removed.':
      'لم تبقَ أهداف ظاهرة. يمكن تشغيل الحركة المحفوظة أو حذفها.',
  'Select at least one visible element.':
      'حدّد عنصرًا ظاهرًا واحدًا على الأقل.',
  'This selection has no valid focus bounds.':
      'لا يمكن حساب حدود تركيز صالحة لهذا التحديد.',
  'Wait for the scene to finish loading.': 'انتظر اكتمال تحميل المشهد.',
  'Selection exceeds the supported camera framing range.':
      'التحديد يتجاوز نطاق التأطير الذي تدعمه الكاميرا.',
  'Framing is captured when applied. Moving elements, changing timing or ungrouping does not change it. Update framing explicitly to use current elements.': 'يُحفظ الكادر عند التطبيق. تحريك العناصر أو تغيير توقيتها أو فك التجميع لا يغيّره. حدّث الكادر صراحةً لاستخدام العناصر الحالية.',
  'Focus': 'تركيز',
  'Scene playback': 'تشغيل المشهد',
  'Project playback': 'تشغيل المشروع',

  'Adjust timing to see framing': 'اضبط التوقيت لعرض التأطير',
  'Check highlighted settings.': 'راجع الإعدادات المشار إليها.',
  'Focus disabled': 'التركيز معطّل',
  'Saved camera effect': 'تأثير كاميرا محفوظ في المشروع',
  'Space around element': 'المساحة حول العنصر',
  'Return transition (s)': 'مدة الرجوع (ث)',
  'Effect ends at': 'ينتهي التأثير عند',
  'Enable focus effect': 'تفعيل تأثير التركيز',
  'Disable without removing settings': 'تعطيل مع الاحتفاظ بالإعدادات',
  'Remove focus effect': 'إزالة تأثير التركيز',
  'Preview motion': 'معاينة الحركة',
  'Show framing': 'عرض التأطير',
  'Motion preview · not saved': 'معاينة الحركة · غير محفوظة',
  'Video framing · editor guide': 'إطار الفيديو · دليل للمحرر فقط',
  'Temporary playback · with audio': 'تشغيل مؤقت · مع الصوت',
  'Range start': 'البداية',
  'Range end': 'النهاية',
  'Fit range': 'تكبير النطاق',
  'Full timeline': 'الوقت الكامل',
  'Time around selection': 'الوقت حول الجزء المحدد',
  'Loop on': 'التكرار مفعّل',
  'Loop off': 'التكرار متوقف',

  'The camera stays focused until the scene ends. Later camera effects are not allowed.': 'تظل الكاميرا مركّزة حتى نهاية المشهد؛ لا يمكن إضافة حركة كاميرا لاحقة دون تفعيل الرجوع.',
  "Focus on element": "ركّز عليه",
  "Preview selected segment": "معاينة الجزء المحدد",
  "Preview range": "نطاق المعاينة",
  "Loop this segment": "تكرار الجزء",
  "Focus transition (s)": "مدة الانتقال للتركيز (ث)",
  "Focus hold (s)": "مدة التركيز (ث)",
  "Return to starting camera": "الرجوع لوضع الكاميرا عند البداية",
  "Frame this element smoothly, then optionally return.":
      "قرّب الكاميرا بسلاسة على العنصر، مع إمكانية الرجوع.",
  "Framing is captured when applied. Moving the element or changing its timing later does not move this effect.": "يُحفظ موضع التركيز وقت التطبيق. تحريك العنصر أو تغيير توقيته لاحقًا لا يغيّر هذا التأثير.",
  "Temporary playback range. Your project and export stay unchanged.":
      "نطاق تشغيل مؤقت؛ لا يغيّر المشروع أو إعدادات التصدير.",
  "Before selection (s)": "قبل الجزء المحدد (ث)",
  "After selection (s)": "بعد الجزء المحدد (ث)",
  "Enter a valid time.": "أدخل وقتًا صحيحًا.",
  "Invalid focus timing.": "توقيت التركيز غير صحيح.",
  "Select one visible element.": "حدّد عنصرًا واحدًا ظاهرًا.",
  "This element has no valid focus bounds.":
      "لا يمكن حساب حدود التركيز لهذا العنصر.",
  "Focus overlaps an existing camera effect. Choose another time.":
      "التركيز يتعارض مع حركة كاميرا موجودة. اختر وقتًا آخر.",
  "The camera has an invalid start state.":
      "وضع الكاميرا عند البداية غير صالح.",
  "No playable segment is available.": "لا يوجد جزء صالح للتشغيل.",
  "Preview end must follow its start.":
      "نهاية المعاينة يجب أن تكون بعد البداية.",
  "Select a visible element to preview.": "حدّد عنصرًا ظاهرًا لمعاينته.",
  "Invalid preview margin.": "وقت هامش المعاينة غير صحيح.",

  'Move only': 'نقل فقط',
  'Drag selected elements without resizing':
      'اسحب العناصر المحددة دون تغيير حجمها',
  'Delete selected elements': 'حذف العناصر المحددة',
  'Favorites': 'المفضلة',
  'Add to favorites': 'إضافة للمفضلة',
  'Remove from favorites': 'إزالة من المفضلة',
  'Star a shape to find it here.': 'اضغط نجمة أي شكل ليظهر هنا.',
  'Browse shapes': 'تصفح الأشكال',
  'Could not save favorites. Try again.': 'تعذر حفظ المفضلة. حاول مرة أخرى.',

  'Edit shape': 'تعديل الشكل',
  'Curvature': 'الانحناء',
  'Arrowhead size': 'حجم رأس السهم',
  'Reverse arrow direction': 'عكس اتجاه السهم',
  'Reset shape': 'استعادة الشكل الأصلي',
  'Drag the handles or use the controls below.':
      'اسحب المقابض أو استخدم أدوات التحكم أدناه.',

  'Lock the image in Layers, then use the pen, line or arrow tool above it. Annotations draw in order with their own delay and drawing duration. Select both and Group to move or resize together.': 'اقفل الصورة من الطبقات، ثم استخدم القلم أو الخط أو السهم فوقها. تُرسم التعليقات بالتتابع ولكل منها تأخير ومدة رسم. حدّد الصورة والتعليق واختر تجميع لتحريكهما أو تحجيمهما معًا.',
  "Import PNG / JPEG": "استيراد PNG / JPEG",
  "Image settings": "إعدادات الصورة",
  "Images follow the drawing order and remain visible until the scene ends. Duration controls the entrance.": "الصور تتبع ترتيب الرسم وتظل ظاهرة حتى نهاية المشهد. المدة تتحكم في ظهور العنصر.",
  "Instant": "ظهور مباشر",
  "Image reveal": "كشف الصورة تدريجيًا",
  "Image timing": "توقيت الصورة",
  "Image frame and background": "إطار الصورة وخلفيتها",
  "Image padding (px)": "المسافة الداخلية (بكسل)",
  "Corner radius (px)": "استدارة الحواف (بكسل)",
  "Frame width (px)": "سمك الإطار (بكسل)",
  "Frame color": "لون الإطار",
  "Image background": "خلفية الصورة",
  "Drag on the original image to crop. The original is kept.":
      "اسحب فوق الصورة الأصلية لتحديد القص. تُحفظ الصورة الأصلية دون تغيير.",
  "Reset crop": "إلغاء القص",
  "Crop left (%)": "القص من اليسار (%)",
  "Crop top (%)": "القص من الأعلى (%)",
  "Crop width (%)": "عرض القص (%)",
  "Crop height (%)": "ارتفاع القص (%)",
  "Could not apply image settings": "تعذر تطبيق إعدادات الصورة",
  "Could not load image": "تعذر تحميل الصورة",

  'Drag to reorder scenes': 'اسحب لترتيب المشاهد',
  'Could not complete the project action. Please try again.':
      'تعذر إكمال الإجراء. حاول مرة أخرى.',
  'Repair and update approved artwork': 'إصلاح الرسومات المعتمدة وتحديثها',
  'Detailed element analysis timed out. Saved artwork is unchanged. Retry or select animation regions manually.': 'انتهت مهلة تحليل العناصر التفصيلي. الرسومات المحفوظة لم تتغير. أعد المحاولة أو حدّد مناطق التحريك يدويًا.',
  'Analyzing detailed element boundaries. This may take several minutes; you can cancel. Saved artwork is unchanged.': 'جارٍ تحليل حدود العناصر بالتفصيل. قد يستغرق ذلك عدة دقائق ويمكنك إلغاء العملية. الرسومات المحفوظة لم تتغير.',
  'Number of scenes': 'عدد المشاهد',
  'From the script': 'حسب الاسكريبت',
  'Between scenes': 'الانتقال بين المشاهد',
  'Project transition': 'انتقال المشروع',
  'Cut to an empty board': 'قطع إلى سبورة فارغة',
  'Fade to an empty board': 'تلاشي إلى سبورة فارغة',
  'Wipe to an empty board': 'مسح إلى سبورة فارغة',
  'Each scene gets a separate full-resolution image. Generate and approve each scene, then add them in order.': 'لكل مشهد صورة مستقلة بالدقة الكاملة. ولّد كل مشهد واعتمده، ثم أضف المشاهد بالترتيب.',
  'Planning again keeps approved scenes and adds a new plan. Use Add scene to continue the current sequence.': 'إعادة التخطيط تُبقي المشاهد المعتمدة وتضيف خطة جديدة. استخدم إضافة مشهد لتكملة التسلسل الحالي.',
  'Describe the next scene': 'صف المشهد التالي',
  'Add scene': 'إضافة مشهد',
  'Approved scenes': 'المشاهد المعتمدة',
  'Only approved scenes are added.': 'تُضاف المشاهد المعتمدة فقط.',
  'The plan did not match the requested scene count. Choose a count and plan again. Saved artwork is unchanged.': 'الخطة لم تطابق عدد المشاهد المطلوب. اختر العدد وأعد التخطيط. الرسومات المحفوظة لم تتغير.',
  'Sign in to ChatGPT from Script studio, then retry. Saved artwork is unchanged.': 'سجّل الدخول إلى ChatGPT من استوديو الاسكريبت، ثم أعد المحاولة. الرسومات المحفوظة لم تتغير.',
  'The image service rejected authentication after reconnecting. You are not signed out. Try again later. Saved artwork is unchanged.': 'رفضت خدمة الصور بيانات الاعتماد بعد إعادة الاتصال. لم يتم تسجيل خروجك. حاول لاحقًا. الرسومات المحفوظة لم تتغير.',
  'The image generation limit was reached. Wait for it to reset. Saved artwork is unchanged.':
      'وصلت إلى حد توليد الصور. انتظر تجدد الحد. الرسومات المحفوظة لم تتغير.',

  'Save board snapshot (PNG, 4K+)': 'حفظ لقطة الرسم (PNG، 4K أو أعلى)',
  'Saving snapshot...': 'جارٍ حفظ اللقطة...',
  'Snapshot saved': 'تم حفظ اللقطة',

  'Select and move': 'تحديد وتحريك',
  'Freehand pen': 'قلم حر',
  'Draw line': 'رسم خط',
  'Draw arrow': 'رسم سهم',
  'Draw rectangle': 'رسم مستطيل',
  'Draw ellipse': 'رسم دائرة أو بيضاوي',
  'Swooping underline': 'خط تأكيد منحني',
  'Wavy underline': 'خط متموج',
  'Zigzag underline': 'خط متعرج',
  'Hatching': 'تهشير',
  'Loose oval ring': 'دائرة تحديد حرة',
  'Bottom bracket': 'إطار سفلي',
  'Checkmark': 'علامة صح',
  'Cross mark': 'علامة ×',
  'Spiral': 'لفة حلزونية',
  'Corner frame': 'زوايا تحديد',
  'Choose a shape, then drag on the canvas':
      'اختر شكلًا، ثم اسحب على لوحة الرسم لتحديد حجمه',
  'Doodle presets': 'أشكال الشخبطة',
  'Doodle library': 'مكتبة الأشكال',
  'Underlines': 'خطوط التأكيد',
  'Arrows': 'الأسهم',
  'Frames & brackets': 'الإطارات والأقواس',
  'Marks & accents': 'العلامات والزخارف',
  'Shading & texture': 'التظليل',
  'Double underline': 'خط تأكيد مزدوج',
  'Looping flourish': 'خط بلفة',
  'Scribble ground': 'شخبطة أرضية',
  'Curved arrow': 'سهم منحني',
  'Emphasis rays': 'علامات تأكيد',
  'Underbrace': 'قوس سفلي',
  'Saved palettes': 'لوحات الألوان المحفوظة',
  'Loading palettes': 'تحميل لوحات الألوان',
  'Could not load palettes': 'تعذر تحميل لوحات الألوان',
  'Could not save palettes': 'تعذر حفظ لوحات الألوان',
  'Save palette': 'حفظ لوحة ألوان',
  'Palette name': 'اسم لوحة الألوان',
  'Delete palette': 'حذف لوحة الألوان',
  'Delete palette?': 'حذف لوحة الألوان؟',
  'Save your current and recent colors as a named palette.':
      'احفظ اللون الحالي وآخر الألوان في لوحة باسم تختاره.',
  'Includes current and recent colors. Saved separately from the drawing.':
      'تضم اللون الحالي وآخر الألوان، وتُحفظ بشكل مستقل عن الرسم.',
  'Up to 12 palettes. Delete one to save another.':
      'حتى ١٢ لوحة. احذف لوحة لحفظ أخرى.',
  'Enter a palette name (up to 40 characters)':
      'أدخل اسمًا للوحة الألوان (حتى ٤٠ حرفًا)',
  'A palette with this name already exists':
      'توجد لوحة ألوان بهذا الاسم بالفعل',
  'Recent colors': 'آخر الألوان',
  'Could not save recent colors': 'تعذر حفظ آخر الألوان',
  'Custom color': 'لون مخصص',
  'Hue': 'درجة اللون',
  'Color saturation and brightness': 'تشبع اللون وسطوعه',
  'Enter six HEX digits': 'أدخل ست خانات لكود HEX',
  'Drawing color': 'لون الرسم',
  'Drawing thickness': 'سمك الرسم',
  'Finish drawing': 'إنهاء الرسم',

  "Image region: approve SVG conversion for hand drawing.":
      "منطقة صورة: حوّلها إلى SVG واعتمدها للرسم باليد.",
  "Add images and approved SVG — images have no pen paths":
      "إضافة الصور وSVG المعتمد — الصور بلا مسارات قلم",
  "Add approved SVG elements to project": "إضافة عناصر SVG المعتمدة للمشروع",

  "Review SVG detail": "مراجعة تفاصيل SVG",
  "Images appear complete unless image animation is enabled in project settings. When regions exist, only those regions are added. Approved SVG regions use the normal vector drawing settings.": "تظهر الصور كاملة إلا عند تفعيل تحريك الصور في إعدادات المشروع. عند تحديد مناطق تُضاف تلك المناطق فقط. مناطق SVG المعتمدة تستخدم إعدادات الرسم المتجه المعتادة.",
  "Suggest detailed element regions": "اقتراح تقسيم تفصيلي للعناصر",
  "Convert regions to detailed SVG locally":
      "تحويل المناطق إلى SVG تفصيلي محليًا",
  "Review region boundaries before converting. SVG tracing preserves detail approximately; paper backgrounds remain. Approve each vector preview independently.": "راجع حدود العناصر قبل التحويل. يحافظ تتبّع SVG على التفاصيل بصورة تقريبية وتبقى الخلفيات الورقية. اعتمد معاينة كل عنصر على حدة.",
  "Vector preview — not yet approved": "معاينة متجهة — لم تُعتمد بعد",
  "Approved SVG element": "عنصر SVG معتمد",
  "Approve SVG element": "اعتماد عنصر SVG",
  "Export approved SVG elements": "تصدير عناصر SVG المعتمدة",
  "Animate reference images": "تحريك ظهور صور المرجع",
  "Off: show each image immediately. On: use the selected entrance style.": "عند الإيقاف: تظهر كل صورة كاملة فورًا. عند التفعيل: يُستخدم أسلوب الظهور المختار.",
  "Unable to open visual reference studio. Your project is unchanged.":
      "تعذر فتح استوديو المرجع البصري. مشروعك لم يتغير.",
  "Could not save the director profile. Your selection and artwork are unchanged.":
      "تعذّر حفظ بروفايل مخرج الفيديو. اختيارك ورسوماتك لم تتغير.",
  "Visual reference studio": "استوديو المرجع البصري",
  "Use your ChatGPT connection. Choose a visual reference once, then review each generated image before approval.": "باستخدام اتصال ChatGPT. اختر المرجع البصري مرة واحدة، ثم راجع كل صورة مولّدة قبل اعتمادها.",
  "Choose visual reference": "اختيار المرجع البصري",
  "Plan reference scenes": "تخطيط مشاهد بالمرجع",
  "Candidate preview \u2014 approved artwork is unchanged":
      "معاينة مقترحة — الرسومات المعتمدة محفوظة",
  "Approve this image": "اعتماد هذه الصورة",
  "Regions retain original pixels and paper background. They reveal as images, not pen paths. Only selected regions are added when regions exist.": "المناطق تحتفظ ببكسلات الصورة وخلفيتها الورقية. الحركة كشف للصورة وليست مسارات قلم. عند تحديد مناطق ستُضاف المناطق المحددة فقط.",
  "Drag over a region in the image": "اسحب لتحديد منطقة في الصورة",
  "Select animation regions": "تحديد مناطق التحريك",
  "Name this image region": "اسم منطقة الصورة",
  "Describe an image revision": "صف التعديل المطلوب على الصورة",
  "Describe a scene revision": "صف التعديل المطلوب على المشهد",
  "Generate scene with reference": "إنشاء مشهد بالمرجع",
  "Propose scene revision": "اقتراح تعديل للمشهد",
  "Generate image with reference": "توليد صورة بالمرجع",
  "Propose image revision": "اقتراح تعديل للصورة",
  "Revise selected element": "تعديل العنصر المحدد",
  "Remove region": "إزالة المنطقة",
  "Approve element revision": "اعتماد تعديل العنصر",
  "Add approved images to project": "إضافة الصور المعتمدة للمشروع",
  "Stop image generation": "إيقاف توليد الصورة",
  "Approved images convert automatically to SVG when added, ready for pen drawing. With regions, each region becomes a separate editable SVG.": "تتحول الصور المعتمدة تلقائيًا إلى SVG عند الإضافة، جاهزة للرسم بالقلم. عند التقسيم، تصبح كل منطقة عنصر SVG مستقلًا قابلًا للتعديل.",
  "Adding converts approved images to SVG locally. New conversions remove near-white exterior backgrounds while preserving enclosed white areas. Review pale edges and shading before use.": "الإضافة تحوّل الصور المعتمدة إلى SVG محليًا. التحويلات الجديدة تزيل الخلفيات الخارجية القريبة من الأبيض وتحافظ على المناطق البيضاء المغلقة. راجع الحواف الفاتحة والتظليل قبل الاستخدام.",
  "Converts automatically to SVG when added.":
      "تتحول تلقائيًا إلى SVG عند الإضافة.",
  "Element separation could not finish. Approved images and completed elements are saved. Continue to retry the remaining scenes.": "تعذر إكمال فصل العناصر. الصور المعتمدة والعناصر المكتملة محفوظة. اضغط التجهيز مجددًا لاستكمال باقي المشاهد.",
  "Clear recent projects": "مسح قائمة المشاريع الأخيرة",
  "Recent list cleared. Project files are kept.":
      "تم مسح القائمة مع الاحتفاظ بملفات المشاريع.",
  "Removed from recents. Project file is kept.":
      "تمت الإزالة من القائمة مع الاحتفاظ بملف المشروع.",
  "Could not update recent projects. Please try again.":
      "تعذر تحديث قائمة المشاريع الأخيرة. حاول مجددًا.",
  "Could not open the project location. The file may have moved or be inaccessible.":
      "تعذر فتح مكان المشروع. ربما نُقل الملف أو تعذر الوصول إليه.",
  "No recent projects. Open a project to add it here.":
      "لا توجد مشاريع أخيرة. افتح مشروعًا لإضافته هنا.",
  "Local project snapshot": "نسخة محلية للمشروع",
  "Drag to reorder": "اسحب لتغيير الترتيب",
  "Project actions": "خيارات المشروع",
  "Show in Finder": "إظهار في Finder",
  "Copy file path": "نسخ مسار الملف",
  "Move up": "نقل لأعلى",
  "Move down": "نقل لأسفل",
  "Remove from recents": "إزالة من القائمة",
  "Prepare and add approved scenes": "تجهيز وإضافة المشاهد المعتمدة",
  "Advanced adjustments": "تعديلات متقدمة",
  "Separating elements": "فصل العناصر",
  "Converting elements to SVG": "تحويل العناصر إلى SVG",
  "Stop preparation": "إيقاف التجهيز",
  "Automatically separate elements and convert them to SVG. Completed work is reused when you continue.": "فصل العناصر وتحويلها إلى SVG تلقائيًا. عند الاستكمال يُستخدم العمل المكتمل دون إعادته.",
  "Preparation stopped. Completed elements are saved; continue to finish the remaining scenes.": "تم إيقاف التجهيز وحفظ العناصر المكتملة؛ يمكنك الاستكمال لتجهيز باقي المشاهد.",
  "Add as SVG for pen drawing": "إضافة كـ SVG للرسم بالقلم",
  "Processing…": "جارٍ التجهيز…",
  "SVG conversion could not finish. Saved images and completed SVG elements are preserved. Retry, or split large images into smaller regions.": "تعذر إكمال تحويل SVG. الصور والعناصر المكتملة محفوظة. أعد المحاولة أو قسّم الصور الكبيرة لمناطق أصغر.",
  "No ChatGPT model is ready. Return to Script studio, refresh the connection and select a model. Saved artwork is unchanged.": "لم يكتمل تحديد موديل ChatGPT. ارجع لاستوديو الاسكريبت وحدّث الاتصال واختر موديلًا. الرسومات المحفوظة لم تتغير.",
  "Could not complete this step. Saved artwork is unchanged. Check ChatGPT connection and image availability.": "تعذر إكمال الخطوة. الرسومات المحفوظة لم تتغير. راجع اتصال ChatGPT وإتاحة توليد الصور.",

  "Custom layout": "توزيع مخصص",
  "Central idea and branches": "فكرة مركزية وفروع",
  "Sequential steps": "خطوات متتابعة",
  "Two-column comparison": "مقارنة بعمودين",
  "Layout updated locally. Review the preview before approval.":
      "تم تغيير التوزيع محليًا دون توكنز. راجع المعاينة قبل الاعتماد.",
  "Built-in illustration": "رسمة جاهزة مدمجة",
  "Composition review": "مراجعة تكوين اللوحة",
  "Check the focal idea, readable captions and meaningful connections before approval.":
      "راجع وضوح الفكرة الأساسية والنصوص وترابط العناصر قبل الاعتماد.",
  "Improve this composition": "تحسين تكوين هذا المشهد",
  "Review how the drawings relate; no connections are defined.":
      "راجع علاقة الرسومات ببعضها؛ لم تُحدد وصلات بينها.",
  "The heading may dominate the board.":
      "العنوان كبير وقد يطغى على محتوى اللوحة.",
  "Some drawings may be too small to read.":
      "بعض الرسومات قد تكون أصغر من أن تظهر بوضوح.",
  "Some elements overlap. Check that the overlap is intentional.":
      "بعض العناصر متداخلة؛ راجع أن التداخل مقصود.",
  "Choosing a font here applies it to the whole text.":
      "اختيار خط من هنا يطبّقه على النص بالكامل.",
  "Arabic font": "الخط العربي",
  "English font": "الخط الإنجليزي",
  "One font for both languages": "خط واحد للغتين",
  "Separate Arabic and English fonts": "خط مستقل لكل لغة",
  "Mixed text uses each language font within the same editable text.":
      "الجملة المختلطة تستخدم خط كل لغة داخل نفس النص القابل للتعديل.",
  "Automatic by text language": "تلقائي حسب لغة النص",
  "Text and drawing style": "الخطوط وأسلوب الرسم",
  "Title font": "خط العناوين",
  "Body font": "خط النصوص",
  "Classic line art": "رسم خطي كلاسيكي",
  "Colored sketchnote": "سكيتش نوت ملوّن",
  "Fonts affect editable text only. Drawings keep their own shapes and colors.": "الخطوط تخص النصوص والعناوين القابلة للتعديل فقط. الرسومات تحتفظ بأشكالها وألوانها.",
  "Clean board, connected visual ideas, dark ink and restrained pastel fills. Review every scene before approval.": "لوحة نظيفة وأفكار بصرية مترابطة وخطوط داكنة وتعبئات لونية هادئة. راجع كل مشهد قبل الاعتماد.",
  "The new drawing style applies when you plan again. Existing drawings are kept.":
      "نمط الرسم الجديد يُطبّق عند إعادة التخطيط. الرسومات الحالية محفوظة.",
  "Design settings saved. Font changes do not use AI tokens.":
      "تم حفظ إعدادات التصميم. تغيير الخطوط لا يستهلك توكنز ذكاء اصطناعي.",
  "Colored sketchnote · editable text and SVG · colors appear on completion": "سكيتش نوت ملوّن · نصوص وSVG قابلة للتعديل · تظهر الألوان عند اكتمال الرسم",
  "Drawing rejected: invalid SVG path syntax. Saved drawings are unchanged.":
      "تم رفض الرسمة: صيغة مسار SVG غير صحيحة. الرسومات المحفوظة لم تتغير.",
  "Drawing rejected: a path is empty or outside the drawing area. Saved drawings are unchanged.": "تم رفض الرسمة: يوجد مسار فارغ أو خارج مساحة الرسم. الرسومات المحفوظة لم تتغير.",
  "Drawing rejected: unsupported color. Use #RRGGBB or none. Saved drawings are unchanged.": "تم رفض الرسمة: لون غير مدعوم؛ الصيغة المطلوبة #RRGGBB أو none. الرسومات المحفوظة لم تتغير.",
  "Drawing rejected: a path has neither stroke nor fill. Saved drawings are unchanged.":
      "تم رفض الرسمة: يوجد مسار بدون خط أو تعبئة. الرسومات المحفوظة لم تتغير.",
  "Drawing rejected: no drawable strokes. Saved drawings are unchanged.":
      "تم رفض الرسمة: لا توجد مسارات قابلة للرسم. الرسومات المحفوظة لم تتغير.",
  "Drawing rejected: too much vector data. Saved drawings are unchanged.": "تم رفض الرسمة: حجم بيانات الرسم أكبر من المسموح. الرسومات المحفوظة لم تتغير.",
  "Drawing rejected: unsupported SVG features. Saved drawings are unchanged.": "تم رفض الرسمة: تحتوي على خصائص SVG غير مدعومة. الرسومات المحفوظة لم تتغير.",
  "Signed in as {account}": "تم تسجيل الدخول بحساب {account}",
  "Plan: {plan}": "الباقة: {plan}",
  "Sign out": "تسجيل الخروج",
  "Model": "الموديل",
  "Reasoning effort": "مستوى التفكير",
  "Signed in successfully.": "تم تسجيل الدخول بنجاح.",
  "Sign-in failed. Please try again.": "لم يكتمل تسجيل الدخول. حاول مرة أخرى.",
  "Finish signing in in your browser. This page updates automatically.":
      "أكمل تسجيل الدخول في المتصفح. ستتحدث هذه الصفحة تلقائيًا.",
  "Signed out. Your saved work is still available.":
      "تم تسجيل الخروج. ما زال عملك المحفوظ متاحًا.",
  "Could not save model preferences. Your current selection still works.":
      "تعذر حفظ تفضيلات الموديل. اختيارك الحالي ما زال يعمل.",
  "effort.none": "بدون تفكير إضافي",
  "effort.minimal": "أدنى",
  "effort.low": "منخفض",
  "effort.medium": "متوسط",
  "effort.high": "مرتفع",
  "effort.xhigh": "مرتفع جدًا",
  "effort.max": "أقصى",
  "effort.ultra": "فائق",

  "Script studio": "استوديو الاسكريبت",
  "Script": "الاسكريبت",
  "Scenes and preview": "المشاهد والمعاينة",
  "Approved library": "المكتبة المعتمدة",
  "Connect Codex": "ربط Codex",
  "Refresh connection": "تحديث الاتصال",
  "Sign in with ChatGPT": "تسجيل الدخول بحساب ChatGPT",
  "Tokens this session: {input} in / {output} out":
      "توكنز هذه الجلسة: {input} إدخال / {output} إخراج",
  "Stop": "إيقاف",
  "Retry loading drafts": "إعادة تحميل المسودات",
  "Plan first, reuse approved drawings, then generate only what is missing.": "خطّط أولًا، وأعد استخدام الرسومات المعتمدة، ثم أنشئ العناصر الناقصة فقط.",
  "Codex receives your script, brief and matching library descriptions when you generate. Uses your ChatGPT account limits; no API key is used.": "عند التوليد، يستقبل Codex الاسكريبت والتوجيهات وأوصاف العناصر المناسبة من المكتبة. يستخدم حدود حساب ChatGPT دون مفتاح API.",
  "Video script": "اسكريبت الفيديو",
  "Audience, style and recurring characters":
      "الجمهور والأسلوب والشخصيات المتكررة",
  "Whiteboard Classic · editable SVG drawings · original colors appear on completion": "وايت بورد كلاسيكي · رسومات SVG قابلة للتعديل · تظهر الألوان الأصلية عند الاكتمال",
  "Plan scenes": "تخطيط المشاهد",
  "Start with your script to plan scenes.":
      "ابدأ بإدخال الاسكريبت لتخطيط المشاهد.",
  "This scene has missing drawings. Generate them or choose approved library assets.": "توجد رسومات ناقصة في هذا المشهد. أنشئها أو اختر عناصر معتمدة من المكتبة.",
  "Generate missing drawings": "إنشاء الرسومات الناقصة",
  "Approve scene and save drawings": "اعتماد المشهد وحفظ الرسومات",
  "Approved": "معتمد",
  "Editable text": "نص قابل للتعديل",
  "Reused from library": "مستخدم من المكتبة",
  "Draft drawing": "رسم مسودة",
  "New drawing needed": "يحتاج رسمًا جديدًا",
  "Describe a change to this scene": "صف تعديلًا لهذا المشهد",
  "Revise this scene only": "تعديل هذا المشهد فقط",
  "Search names, categories and tags":
      "البحث بالأسماء والتصنيفات والكلمات المفتاحية",
  "Open library folder": "فتح فولدر المكتبة",
  "No approved drawings yet.": "لا توجد رسومات معتمدة بعد.",
  "Approved scenes: {count}": "المشاهد المعتمدة: {count}",
  "Add approved scenes to project": "إضافة المشاهد المعتمدة للمشروع",
  "Choose an approved drawing": "اختيار رسم معتمد",
  "Replace this draft plan?": "استبدال خطة المسودة؟",
  "A new plan replaces these draft scenes after successful generation. Approved library drawings and your project stay available.": "تستبدل الخطة الجديدة مشاهد المسودة بعد نجاح التوليد. تبقى رسومات المكتبة المعتمدة ومشروعك محفوظة.",
  "Create new plan": "إنشاء خطة جديدة",
  "Automatic attention review is complete. Send a specific follow-up to reconsider camera motion.": "اكتملت مراجعة توجيه الانتباه التلقائية. أرسل طلبًا محددًا جديدًا لمراجعة حركة الكاميرا.",
  "Kept the existing semantic reveal and emphasis; no additional camera movement was needed.":
      "تم الاحتفاظ بالظهور والتأكيد الدلالي الموجودين دون إضافة حركة كاميرا.",
  "Visual attention review was unavailable; the complete board was kept.":
      "تعذرت المراجعة البصرية لتوجيه الانتباه؛ تم الاحتفاظ باللوحة كاملة.",
  "Independent context boundaries were not verified; the complete board was kept instead of accepting a crop.":
      "لم تُتحقق حدود مستقلة للسياق؛ تم الاحتفاظ باللوحة كاملة بدل قبول قصّها.",
  "The optional attention review did not approve a safe camera change; the complete board was kept.": "لم توافق مراجعة توجيه الانتباه الاختيارية على تغيير آمن للكاميرا؛ تم الاحتفاظ باللوحة كاملة.",
  "Reviewing attention without unnecessary camera movement…":
      "جارٍ مراجعة توجيه الانتباه دون حركة كاميرا غير ضرورية…",
  "Reading current scene speech…": "جارٍ قراءة توقيت كلام المشهد الحالي…",
  "Camera focus cannot replace manual camera moves.":
      "لا يمكن لتركيز الكاميرا استبدال حركات الكاميرا اليدوية.",
  "Invalid camera focus request.": "طلب تركيز الكاميرا غير صالح.",
  "Read current scene speech before focusing the camera.":
      "راجع توقيت صوت المشهد ولقطة منه قبل تركيز الكاميرا.",
  "Invalid camera focus target.": "منطقة تركيز الكاميرا غير صالحة.",
  "The focus target already fills the view.":
      "منطقة التركيز تملأ العرض بالفعل.",
  "This phrase has no quiet camera window after the target appears.":
      "لا تتيح هذه العبارة وقتًا هادئًا للكاميرا بعد اكتمال ظهور العنصر.",
  "Could not preview this scene. Try revising its drawings.":
      "تعذّرت معاينة المشهد. جرّب تعديل رسوماته.",
  "Pause preview": "إيقاف المعاينة مؤقتًا",
  "Preview drawing": "معاينة الرسم",
  "Install Codex on this device, then reconnect.":
      "ثبّت Codex على الجهاز ثم أعد الاتصال.",
  "Sign in to ChatGPT, then refresh the connection.":
      "سجّل دخول ChatGPT ثم حدّث الاتصال.",
  "Could not verify account limits. Try reconnecting.":
      "تعذّر التحقق من حدود الحساب. أعد الاتصال.",
  "Your Codex limit is reached. Saved work is still available.":
      "وصلت إلى حد استخدام Codex. عملك المحفوظ ما زال متاحًا.",
  "Could not open sign-in. Try again.":
      "تعذّر فتح تسجيل الدخول. حاول مرة أخرى.",
  "Connection lost. Saved drafts are available; reconnect to continue.":
      "انقطع الاتصال. المسودات محفوظة؛ أعد الاتصال للاستكمال.",
  "Stopped. Completed drafts are saved.":
      "تم الإيقاف. المسودات المكتملة محفوظة.",
  "The generated result was invalid. Your previous draft is unchanged.":
      "نتيجة التوليد غير صالحة. لم تتغير المسودة السابقة.",
  "Could not complete this step. Your saved work is unchanged. Try again.":
      "تعذّر إتمام الخطوة. عملك المحفوظ لم يتغير. حاول مرة أخرى.",
  "Connected to Codex.": "تم الاتصال بـCodex.",
  "Finish signing in in your browser, then refresh the connection.":
      "أكمل تسجيل الدخول في المتصفح ثم حدّث الاتصال.",
  "Using your saved plan. No AI request needed.":
      "استخدام الخطة المحفوظة دون طلب جديد للذكاء الاصطناعي.",
  "Plan saved. Review scenes, then generate missing drawings.":
      "تم حفظ الخطة. راجع المشاهد ثم أنشئ الرسومات الناقصة.",
  "Generating missing drawings…": "جارٍ إنشاء الرسومات الناقصة…",
  "Preview ready. Check the drawing animation before approval.":
      "المعاينة جاهزة. راجع حركة الرسم قبل الاعتماد.",
  "Scene approved. Its drawings are saved for reuse.":
      "تم اعتماد المشهد وحفظ رسوماته لإعادة الاستخدام.",
  "people": "أشخاص",
  "technology": "تقنية",
  "education": "تعليم",
  "business": "أعمال",
  "objects": "أشياء",
  "symbols": "رموز",
  "nature": "طبيعة",
  "health": "صحة",
  "Redraw this element": "إعادة رسم هذا العنصر",
  "Describe the drawing change": "صف التغيير المطلوب في الرسم",
  "Generate revised drawing": "إنشاء الرسم المعدّل",

  "SVG drawing guide": "دليل رسم SVG",
  "Clean paths make better pen animation.":
      "المسارات النظيفة تعطي حركة قلم أفضل.",
  "How colors appear": "كيف تظهر الألوان",
  "During drawing, MBSketch follows paths using the pen color and width in project settings. Original SVG colors appear when the element is complete. The SVG alone does not enable gradual hand coloring.": "أثناء الرسم، يتتبّع MBSketch المسارات بلون القلم وسُمكه من إعدادات المشروع. تظهر ألوان SVG الأصلية عند اكتمال العنصر. ملف SVG وحده لا يضيف تلوينًا تدريجيًا باليد.",
  "True vector artwork": "رسومات متجهة حقيقية",
  "Use paths and vector shapes, not embedded PNG or JPG images. Renaming an image to SVG does not create drawable paths.": "استخدم المسارات والأشكال المتجهة، وليس صور PNG أو JPG مضمّنة. تغيير امتداد الصورة إلى SVG لا ينشئ مسارات قابلة للرسم.",
  "One path per pen stroke": "مسار لكل ضربة قلم",
  "Keep line art as centerline paths with stroke and fill=\"none\" where no fill is needed. Do not expand pen strokes into filled outlines: the pen may trace both edges instead of drawing one stroke. Check auto-traced images for this problem.": "احتفظ بالخطوط كمسارات وسطية باستخدام stroke وfill=\"none\" عند عدم الحاجة للتعبئة. لا تحوّل سُمك الضربة إلى حدود ممتلئة؛ فقد يتتبّع القلم الحافتين بدل رسم ضربة واحدة. راجع هذه المشكلة في الصور المحوّلة تلقائيًا إلى مسارات.",
  "Order and direction": "الترتيب والاتجاه",
  "Arrange SVG elements in the intended drawing order while preserving visual stacking. Choose each path start and direction deliberately; separate strokes that need a pen lift. Layer names alone do not control animation.": "رتّب عناصر SVG حسب تسلسل الرسم المطلوب مع الحفاظ على تراكب الأشكال. حدّد بداية كل مسار واتجاهه، وافصل الضربات التي تحتاج رفع القلم. أسماء الطبقات وحدها لا تتحكم في الحركة.",
  "Smooth, efficient curves": "منحنيات سلسة وخفيفة",
  "Use smooth curves with only enough points to preserve the shape. Remove duplicate paths, stray points and accidental tiny segments. No single point count or file size guarantees quality.": "استخدم منحنيات سلسة بعدد نقاط يكفي للحفاظ على الشكل. احذف المسارات المكررة والنقاط الزائدة والأجزاء الصغيرة غير المقصودة. لا يوجد عدد نقاط أو حجم ملف واحد يضمن الجودة.",
  "Clean color regions": "مناطق تلوين سليمة",
  "Close intended color regions and set fill and fill-rule to preserve holes. Prefer flat colors for predictable results. Avoid duplicating shared boundaries, which can make the pen trace them again.": "أغلق مناطق التلوين المقصودة وحدّد fill وfill-rule للحفاظ على الفراغات. فضّل الألوان المسطحة لنتائج أكثر قابلية للتوقع. تجنّب تكرار الحدود المشتركة حتى لا يعيد القلم تتبّعها.",
  "Canvas and margins": "مساحة الرسم والهوامش",
  "Provide a valid viewBox and positive, proportional dimensions. Leave room for stroke edges without excessive empty margins. Prefer numeric coordinates. A 1000 × 1000 viewBox defines coordinates, not image resolution.": "حدّد viewBox صحيحًا وأبعادًا موجبة ومتناسقة. اترك مساحة لأطراف الخطوط دون هوامش فارغة كبيرة، وفضّل الإحداثيات الرقمية. viewBox بمقاس 1000 × 1000 يحدّد الإحداثيات وليس دقة الصورة.",
  "Simple, self-contained SVG": "ملف SVG بسيط ومستقل",
  "Keep styles inside the file; prefer explicit fill, stroke and stroke-width. Avoid external resources, blur, shadows, masks and complex clipping for the most predictable drawing. Effects can look different during animation and on completion.": "احتفظ بالتنسيقات داخل الملف، وفضّل تحديد fill وstroke وstroke-width مباشرة. تجنّب الموارد الخارجية والتمويه والظلال والأقنعة والقص المعقّد لأكثر نتائج الرسم استقرارًا. قد تختلف المؤثرات أثناء الحركة عن الشكل المكتمل.",
  "Text and handwriting": "النصوص والكتابة اليدوية",
  "Convert text to paths to preserve its appearance without installed fonts, retaining Arabic shaping and joined letters. Font outlines are not handwriting: natural writing requires the actual letter strokes in writing order.": "حوّل النصوص إلى مسارات لتثبيت مظهرها دون خطوط مُثبّتة، مع الحفاظ على تشكيل العربية واتصال حروفها. حدود الخط الطباعي ليست كتابة يدوية؛ الكتابة الطبيعية تحتاج مسارات ضربات الحروف بترتيب كتابتها.",
  "Preview at the final size": "المعاينة بالحجم النهائي",
  "Check both animation and finished artwork at the intended size and zoom. Adjust the pen width in the app. SVG paths do not need a 300 DPI setting; video sharpness also depends on export resolution and compression.": "راجع الحركة والرسم المكتمل عند حجم العرض والتكبير المطلوبين، واضبط سُمك القلم داخل البرنامج. مسارات SVG لا تحتاج إعداد 300 DPI؛ وتتأثر حدة الفيديو أيضًا بدقة التصدير والضغط.",
  "Copy guide": "نسخ الدليل",
  "Copy AI prompt": "نسخ طلب للذكاء الاصطناعي",
  "Copied to clipboard": "تم النسخ إلى الحافظة",
  "Could not copy. Select the text and copy it manually.":
      "تعذّر النسخ. حدّد النص وانسخه يدويًا.",
  "Create a complete, valid SVG for: [describe your drawing]. Prepare it for sequential pen drawing in MBSketch using the requirements below. Do not add hidden or duplicate guide paths. Deliver the SVG file.": "أنشئ ملف SVG صالحًا ومكتملًا للرسم التالي: [اكتب وصف الرسم]. جهّزه للرسم المتتابع بالقلم داخل MBSketch وفق المتطلبات التالية. لا تضف مسارات توجيه خفية أو مكررة. سلّم ملف SVG.",

  'Hold after drawing (s)': 'تثبيت المشهد بعد الرسم (ث)',
  'Keep the completed scene visible while narration continues. 0 adds no extra time.': 'يظل المشهد مكتملًا بعد انتهاء الرسم وحركة الكاميرا بينما يستمر الشرح. صفر لا يضيف وقتًا.',
  'Graphite pencil': 'رصاص جرافيت',
  'Disable Snapping': 'إيقاف الالتقاط الذكي',
  'Enable Snapping': 'تشغيل الالتقاط الذكي',
  'Rotation (°)': 'الدوران (°)',
  'Preview a sound, then select it.':
      'استمع للصوت، ثم اضغط على بطاقته لاختياره.',
  '12 seconds · Writing sound': 'حوالي 12 ثانية · صوت كتابة',
  'Stop preview': 'إيقاف المعاينة',
  'Preview sound': 'معاينة الصوت',
  'Unable to preview audio.': 'تعذّر تشغيل معاينة الصوت.',
  'Pencil on paper': 'قلم رصاص على الورق',
  'Soft writing': 'كتابة هادئة',
  'Choose audio file': 'اختيار ملف صوت',
  'Only while drawing': 'أثناء الرسم فقط',
  'Fine pen': 'قلم رفيع',
  'Front marker': 'ماركر أمامي',
  'Writing marker': 'ماركر للكتابة',
  'Blue marker': 'ماركر أزرق',
  'Dark skin marker': 'ماركر ببشرة داكنة',
  'Technical pen': 'قلم هندسي',
  'Wheat skin black pencil': 'يد قمحية · رصاص أسود',
  'Wheat skin black fineliner': 'يد قمحية · فلوماستر أسود',
  'Wheat skin ink pen': 'يد قمحية · قلم حبر',
  'Load more graphics': 'عرض المزيد من الرسومات',
  'Library cleanup': 'تنظيف المكتبة',
  'Scan and clean': 'فحص وتنظيف',
  'No invalid graphics found.': 'لم يتم العثور على رسومات تالفة.',
  'Removed {count} invalid graphics.': 'تم حذف {count} من الرسومات التالفة.',
  'Close': 'إغلاق',
  'SVG import results': 'نتائج استيراد SVG',
  'Imported {count} graphics.': 'تم استيراد {count} من الرسومات.',
  'Could not import these files:': 'تعذر استيراد الملفات التالية:',
  'Preview these graphics before exporting:':
      'عاين الرسومات التالية قبل التصدير:',
  'Manage library': 'إدارة المكتبة',
  'Library changes do not remove graphics already placed in scenes.':
      'تعديلات المكتبة لا تحذف الرسومات الموجودة بالفعل داخل المشاهد.',
  'No saved graphics found.': 'لا توجد رسومات محفوظة مطابقة.',
  'Unable to update the library. Please try again.':
      'تعذر تحديث المكتبة. حاول مرة أخرى.',
  'SVG imported with its original margins to protect stroke edges.':
      'تم استيراد SVG مع الاحتفاظ بهوامشه الأصلية لحماية أطراف الرسم.',
  'SVG imported. Some effects may look different during drawing. Preview the animation before exporting.': 'تم استيراد SVG. قد تختلف بعض التأثيرات أثناء الرسم؛ عاين الحركة قبل التصدير.',
  'Preview hands': 'معاينة الأيدي',
  'Choose a drawing hand': 'اختر يد الرسم',
  'Import a PNG in project settings': 'استورد صورة PNG من إعدادات المشروع',
  'Unlock layer': 'فتح قفل الطبقة',
  'Lock layer': 'قفل الطبقة',
  'Hide layer': 'إخفاء الطبقة',
  'Show layer': 'إظهار الطبقة',
  'Drag to reorder layers': 'اسحب لتغيير ترتيب الطبقات',
  'Top layers draw last. Drag the handle to reorder.':
      'الطبقات الأعلى تُرسم أخيرًا. اسحب المقبض لتغيير الترتيب.',

  'Bundled Arabic font': 'خط عربي مدمج',
  'Arabic text uses the bundled Noto Sans Arabic font.':
      'يُرسم النص العربي باستخدام خط Noto Sans Arabic المدمج.',
  'The selected font is missing characters. Choose an Arabic font.':
      'الخط المختار لا يحتوي على بعض الحروف. اختر خطًا عربيًا.',

  'Font family': 'عائلة الخط',
  'Font style': 'نمط الخط',
  'Regular': 'عادي',
  'Bold': 'عريض',
  'Italic': 'مائل',
  'Bold Italic': 'عريض مائل',
  'Underline': 'تسطير',
  'Strikethrough': 'شطب',
  'Text color': 'لون النص',
  'Write your text': 'اكتب النص هنا',
  'Live preview': 'معاينة مباشرة',
  'Write text to preview it': 'اكتب نصًا لعرض المعاينة',
  'The same outlines used on the canvas and in export.':
      'نفس المسارات المستخدمة على اللوحة وفي التصدير.',
  'Search fonts': 'البحث في الخطوط',
  'Bundled font': 'خط مدمج مع التطبيق',
  'The imported file supplies its own font face. Choose its bold or italic file for another style.': 'ملف الخط يحتوي على نمطه الأصلي. اختر ملف النمط العريض أو المائل لتغيير النمط.',
  'Unable to open this font file.': 'تعذر فتح ملف الخط.',
  'Unable to save this font file.': 'تعذر حفظ ملف الخط داخل البرنامج.',
  'Import and save font (TTF / OTF)': 'استيراد وحفظ خط (TTF / OTF)',
  'Import and save font': 'استيراد وحفظ خط',
  'Saved fonts stay available in MBSketch if the original file is removed.':
      'تظل الخطوط المحفوظة متاحة داخل البرنامج حتى بعد حذف الملف الأصلي.',
  'Saved in MBSketch': 'محفوظة داخل البرنامج',
  'Included with MBSketch': 'مدمجة مع البرنامج',
  'Device fonts': 'خطوط الجهاز',
  'Available offline': 'متاح دون الملف الأصلي',
  'Save when selected': 'يُحفظ عند اختياره',
  'Remove saved font': 'إزالة الخط المحفوظ',
  'Remove saved font?': 'إزالة الخط المحفوظ؟',
  'Text already using this font keeps its embedded copy.':
      'النصوص التي تستخدم هذا الخط تحتفظ بنسختها المضمّنة.',
  'Unable to render this font. Choose another font file.':
      'تعذر رسم هذا الخط. اختر ملف خط آخر.',
  'Choose a font, adjust its style and preview the actual drawing before adding it.':
      'اختر الخط واضبط نمطه وعاين الرسم الفعلي قبل إضافته.',
  'B': 'عريض',
  'I': 'مائل',
  'U': 'تسطير',
  'S': 'شطب',
  'Character': 'شخصية',
  'Rectangle': 'مستطيل',
  'Rectangle-rounded': 'مستطيل مستدير',
  'Square': 'مربع',
  'Square-rounded': 'مربع مستدير',
  'Circle': 'دائرة',
  'Ellipse-Vertical': 'شكل بيضاوي',
  'Line-Horizontal': 'خط أفقي',
  'Triangle': 'مثلث',
  'Speech-Bubble': 'فقاعة كلام',
  'Thought-Bubble': 'فقاعة تفكير',
  'crossfade': 'تلاشي',
  'wipe': 'مسح',
  'none': 'بدون',
  's': 'ث',
  'Complex-script shaping is not yet equivalent to WPF. Import outlined SVG for reference geometry.': 'تشكيل النصوص المركبة لم يطابق WPF بعد. استورد النص كمسارات SVG للحصول على شكله المرجعي.',
  'Relative or implicit nested SVG viewport dimensions are not yet supported during stroke drawing.':
      'أبعاد SVG الداخلية النسبية أو غير المحددة غير مدعومة بعد أثناء الرسم.',
  'Nested SVG viewport clipping requires reference validation; viewport bounds retained.':
      'قص SVG الداخلي يحتاج إلى مقارنة مرجعية؛ تم الاحتفاظ بحدود اللوحة.',
  'This SVG clip path is not yet supported during stroke drawing.':
      'قناع قص SVG هذا غير مدعوم بعد أثناء الرسم.',
  'SVG clip/mask/filter requires reference validation during stroke drawing; viewport bounds retained.': 'قص وأقنعة وفلاتر SVG تحتاج إلى مقارنة أثناء الرسم؛ تم الاحتفاظ بحدود اللوحة.',
  'Percentage SVG geometry requires reference validation; viewport bounds retained.': 'أبعاد SVG بالنسبة المئوية تحتاج إلى مقارنة مرجعية؛ تم الاحتفاظ بحدود اللوحة.',
  'Language': 'اللغة',
  'Tools': 'أدوات',
  'Header actions': 'أوامر الشريط العلوي',
  "Download Arabic fonts": "تحميل خطوط عربية",
  "These fonts support Arabic and English. Download once, then use offline. The selected font is embedded when you save the project.": "هذه الخطوط تدعم العربية والإنجليزية. حمّل الخط مرة واحدة واستخدمه دون إنترنت. يُضمّن الخط المختار عند حفظ المشروع.",
  "Downloaded • Arabic and English": "محمّل • يدعم العربية والإنجليزية",
  "Arabic and English • Google Fonts": "العربية والإنجليزية • Google Fonts",
  "Device fonts are already installed, but may not contain Arabic letters.":
      "خطوط الجهاز مثبتة بالفعل، لكنها قد لا تحتوي على حروف عربية.",
  "Unable to load fonts. Try again.": "تعذر تحميل قائمة الخطوط. حاول مجددًا.",
  "Could not download the font. Check your connection and try again.":
      "تعذر تنزيل الخط. تحقق من الإنترنت وحاول مجددًا.",
  "Retry": "إعادة المحاولة",
  'Appearance': 'المظهر',
  'Window': 'النافذة',
  'Select All': 'تحديد الكل',
  'Help': 'المساعدة',
  'About MBSketch': 'حول MBSketch',
  'What’s New': 'ما الجديد',
  'File': 'ملف',
  'Edit': 'تحرير',
  'View': 'عرض',
  'light': 'فاتح',
  'dark': 'داكن',
  'system': 'النظام',
  'Reference palette': 'لوحة الألوان المرجعية',
  'Classic palette': 'لوحة الألوان الكلاسيكية',
  'Appearance preference was not saved. This session keeps your choice.':
      'لم يُحفظ اختيار المظهر. سيبقى اختيارك في هذه الجلسة.',
  'New Project': 'مشروع جديد',
  'Open Project': 'فتح مشروع',
  'Opened the cached copy. Use Open Project to reconnect the original file, or save a new copy.': 'تم فتح النسخة المحلية. استخدم فتح المشروع لربط الملف الأصلي، أو احفظ نسخة جديدة.',
  'Update Project': 'تحديث المشروع',
  'Save a New Copy': 'حفظ نسخة جديدة',
  'Saving project…': 'جارٍ حفظ المشروع…',
  'Project updated': 'تم تحديث المشروع',
  'Project file changed outside MBSketch. Reopen it or save a new copy.':
      'الملف اتعدل خارج البرنامج. افتحه من جديد أو احفظ نسخة جديدة.',
  'Could not update the project. Reopen the file or save a new copy.':
      'تعذر تحديث المشروع. افتح الملف من جديد أو احفظ نسخة جديدة.',
  'Project saved, but the recent projects list could not be updated.':
      'تم حفظ المشروع، لكن تعذر تحديث قائمة المشاريع الأخيرة.',
  'Save Project': 'حفظ المشروع',
  'Close Project': 'إغلاق المشروع',
  'Save': 'حفظ',
  'Cancel': 'إلغاء',
  'Done': 'تم',
  'Apply': 'تطبيق',
  'Create': 'إنشاء',
  'Remove': 'إزالة',
  'Delete': 'حذف',
  'Discard': 'تجاهل',
  'Undo': 'تراجع',
  'Redo': 'إعادة',
  'Element outlines overlap on visible pixels. Review Isolate element before converting; shared pixels must belong to one element only.': 'حدود العناصر متداخلة على أجزاء ظاهرة من الرسم. راجع «عزل العنصر» قبل التحويل؛ يجب أن ينتمي كل جزء لعنصر واحد فقط.',
  'Isolate element': 'عزل العنصر',
  'Preview isolated element': 'معاينة العنصر منفردًا',
  'Outline only this element. Close each outline, then add separate outlines for disconnected details. Existing pixels are preserved; nearby objects stay outside.': 'حدد حدود العنصر فقط بالنقر حوله، ثم أغلق المسار. أضف مسارات مستقلة للأجزاء المنفصلة مثل دوائر التفكير، واستبعد الرسومات المجاورة. تُحفظ البكسلات الأصلية داخل الحدود.',
  'Close outline': 'إغلاق المسار',
  'Undo outline': 'تراجع عن التحديد',
  'Redraw outlines': 'إعادة تحديد الحدود',
  'Apply isolation': 'تطبيق العزل',
  'Clear prompt': 'مسح البرمبت',
  'Undo clear': 'تراجع عن المسح',
  'Clears the prompt and unapproved scenes; keeps the reference and approved artwork.':
      'يمسح البرمبت والمشاهد غير المعتمدة، ويحتفظ بالمرجع والرسومات المعتمدة.',
  'Prompt cleared. Visual reference and approved artwork are kept.':
      'تم مسح البرمبت مع الاحتفاظ بالمرجع البصري والرسومات المعتمدة.',
  'Could not clear the draft. Saved artwork is unchanged.':
      'تعذر مسح المسودة. الرسومات المحفوظة لم تتغير.',
  'Copy': 'نسخ',
  'Cut': 'قص',
  'Paste': 'لصق',
  'Duplicate': 'تكرار',
  'Group': 'تجميع',
  'Save image to device': 'حفظ الصورة على الجهاز',
  'Select an image first': 'حدد صورة أولًا',
  'Image saved': 'تم حفظ الصورة',
  'Could not save image': 'تعذر حفظ الصورة',
  'Ungroup': 'فك التجميع',
  'Copy Graphic': 'نسخ الرسم',
  'Cut Graphic': 'قص الرسم',
  'Paste Graphic': 'لصق الرسم',
  'Create your next whiteboard animation':
      'أنشئ فيديو الرسم على السبورة الخاص بك',
  'Automatically saved on this device': 'محفوظ تلقائيًا على هذا الجهاز',
  'Recent Projects': 'المشاريع الأخيرة',
  'Recover {title}': 'استعادة {title}',
  '{count} scenes': 'عدد المشاهد: {count}',
  'Library': 'المكتبة',
  'Search library': 'البحث في المكتبة',
  'Shapes': 'أشكال',
  'Graphics': 'رسومات',
  'Text': 'نص',
  'Templates': 'قوالب',
  'Add Text': 'إضافة نص',
  'Import SVG': 'استيراد SVG',
  'Character Speaking': 'شخصية تتحدث',
  'Character Thinking': 'شخصية تفكر',
  'Character with Caption': 'شخصية مع تعليق',
  'Title Intro': 'مقدمة بعنوان',
  'Dart Learning: Async Generators': 'تعليم Dart: المولدات غير المتزامنة',
  'Action': 'الأدوات',
  'Actions': 'الأدوات',
  'Preview': 'معاينة',
  'Export': 'تصدير',
  'Layers': 'الطبقات',
  'Scene Settings': 'إعدادات المشهد',
  'Project Settings': 'إعدادات المشروع',
  'Edit Text': 'تحرير النص',
  'Delay (s)': 'التأخير (ث)',
  'Duration (s)': 'المدة (ث)',
  'Width': 'العرض',
  'Height': 'الارتفاع',
  'Font size': 'حجم الخط',
  'Stroke width': 'سُمك القلم',
  'X': 'X',
  'Y': 'Y',
  'Board': 'السبورة',
  'WhiteBoard': 'سبورة بيضاء',
  'Blackboard': 'سبورة سوداء',
  'Greenboard': 'سبورة خضراء',
  'Project title': 'عنوان المشروع',
  'Canvas background': 'خلفية اللوحة',
  'Audio trim': 'قص المقطع',
  'Trim end (seconds)': 'نهاية القص (ثوانٍ)',
  'Use 0 to play to the end of the audio.':
      'استخدم 0 للتشغيل حتى نهاية الملف الصوتي.',
  'Audio trim end must follow its start.':
      'أدخل بداية غير سالبة ونهاية بعدها، أو 0 حتى نهاية الملف.',
  'Audio volume': 'مستوى الصوت',
  'Remove audio': 'إزالة المقطع الصوتي',
  'Camera and voice': 'الكاميرا والتعليق الصوتي',
  'Format and drawing': 'المقاس والرسم',
  'Transitions and audio': 'الانتقالات والصوت',
  'Decrease stroke width': 'تقليل سُمك القلم',
  'Increase stroke width': 'زيادة سُمك القلم',
  'Drawing background': 'خلفية الرسم',
  'White': 'بيضاء',
  'Black': 'سوداء',
  'Green': 'خضراء',
  'Default board': 'الوضع الافتراضي',
  'Transparent': 'شفافة',
  'Solid color': 'لون ثابت',
  'Notebook': 'دفتر مسطر',
  'Graph paper': 'ورق مربعات',
  'Cream': 'كريمية',
  'Chalkboard': 'سبورة طباشير',
  'Soft gradient': 'تدرّج هادئ',
  'Warm white': 'أبيض دافئ',
  'Blueprint': 'مخطط أزرق',
  'Kraft': 'ورق كرافت',
  'Dark': 'داكنة',
  'Linen': 'نسيج كتاني',
  'Branded paper': 'ورق الهوية',
  'Soft paper': 'ورق هادئ',
  'Show my logo in snapshots': 'إظهار شعاري في اللقطات المحفوظة',
  'Applies to saved snapshots only. Videos do not include a personal logo.':
      'يُطبق على اللقطات المحفوظة فقط. الفيديوهات لا تحتوي على شعار شخصي.',
  'Bottom right': 'أسفل اليمين',
  'Bottom left': 'أسفل اليسار',
  'Top right': 'أعلى اليمين',
  'Top left': 'أعلى اليسار',
  'Paper fills the canvas. Artwork keeps its original colors.':
      'الورقة تملأ مساحة الرسم. العناصر تحتفظ بألوانها الأصلية.',
  'Checkerboard is a preview guide only. Export ProRes 4444 MOV for Final Cut, or PNG frames to keep transparency. MP4 cannot retain alpha.': 'المربعات دليل للمعاينة فقط. اختر MOV بترميز ProRes 4444 لاستخدامه في Final Cut، أو إطارات PNG للاحتفاظ بالشفافية. صيغة MP4 لا تحفظ الشفافية.',
  'Aspect Ratio': 'نسبة الأبعاد',
  'YouTube · 1920 × 1080': 'يوتيوب · \u20661920 × 1080\u2069',
  'Shorts / Reels / TikTok · 1080 × 1920':
      'شورتس / ريلز / تيك توك · \u20661080 × 1920\u2069',
  'Square · 1080 × 1080': 'مربع · \u20661080 × 1080\u2069',
  'Entrance Style': 'أسلوب الظهور',
  'Hand Drawn': 'رسم باليد',
  'Fade In': 'ظهور تدريجي',
  'Pop In': 'ظهور متدرج بالحجم',
  'Hand Style': 'شكل اليد',
  'Light Skin': 'بشرة فاتحة',
  'Dark Skin': 'بشرة داكنة',
  'Cartoon': 'كرتونية',
  'Scrap Book': 'قصاصات ورقية',
  'None': 'بدون',
  'Custom': 'مخصص',
  'Choose PNG hand': 'اختيار صورة يد PNG',
  'Change PNG hand': 'تغيير صورة اليد PNG',
  'Scene Transition': 'انتقال المشاهد',
  'Outgoing Transition': 'الانتقال بعد المشهد',
  'Crossfade': 'تلاشي تدريجي',
  'Wipe': 'مسح',
  'Inherit': 'اتباع إعداد المشروع',
  'Transition duration (s)': 'مدة الانتقال (ث)',
  'Background Music': 'موسيقى الخلفية',
  'Scene Voiceover': 'التعليق الصوتي للمشهد',
  'Scene name': 'اسم المشهد',
  'Add Camera Effect': 'إضافة حركة كاميرا',
  'Camera Effect': 'حركة الكاميرا',
  'Camera {start}s → {end}s': 'الكاميرا: {start} ث ← {end} ث',
  'Start frame · drag to set focus': 'الإطار الأول · اسحب لتحديد موضع التركيز',
  'End frame · drag to set focus': 'الإطار الأخير · اسحب لتحديد موضع التركيز',
  'Start time (s)': 'وقت البداية (ث)',
  'End time (s)': 'وقت النهاية (ث)',
  'Start focus X': 'موضع البداية X',
  'Start focus Y': 'موضع البداية Y',
  'End focus X': 'موضع النهاية X',
  'End focus Y': 'موضع النهاية Y',
  'Start zoom': 'تكبير البداية',
  'End zoom': 'تكبير النهاية',
  'Easing': 'التسارع',
  'Linear': 'خطي',
  'Ease In': 'تسارع تدريجي',
  'Ease Out': 'تباطؤ تدريجي',
  'Ease In Out': 'تسارع وتباطؤ',
  'Trim start (seconds)': 'بداية القص (ثوانٍ)',
  'Trim end (0 = full track)': 'نهاية القص (0 = كامل المقطع)',
  'Volume {value}%': 'مستوى الصوت {value}٪',
  'Unsaved changes': 'تغييرات غير محفوظة',
  'Save unsaved changes': 'حفظ التغييرات غير المحفوظة',
  'Save the video annotation document before leaving?':
      'تحب تحفظ مشروع الشرح على فيديو قبل الخروج؟',
  'New edits are still unsaved.': 'لسه فيه تعديلات جديدة لم تُحفظ.',
  'Open video annotation document': 'فتح مشروع شرح على فيديو',
  'Video document could not be opened.': 'تعذّر فتح مشروع الشرح على فيديو.',
  'Locate original video': 'تحديد مكان الفيديو الأصلي',
  'Locate the original video. Its content will be verified before reopening.':
      'حدّد مكان الفيديو الأصلي. هنتحقق من محتواه قبل فتح المشروع.',
  'Save video document as…': 'حفظ مشروع الشرح على فيديو باسم…',
  'Video document could not be saved. The previous file is unchanged.':
      'تعذّر حفظ مشروع الشرح على فيديو. لم يتغيّر الملف السابق.',
  'Save your project before closing?': 'هل تريد حفظ المشروع قبل الإغلاق؟',
  'Project saved': 'تم حفظ المشروع',
  'Add a graphic before exporting.': 'أضف رسمًا قبل التصدير.',
  'Export cancelled': 'تم إلغاء التصدير',
  'Export saved': 'تم حفظ التصدير',
  'Exporting video': 'جارٍ تصدير الفيديو',
  'Cancel export': 'إلغاء التصدير',
  'MP4 video · H.264 · 30 fps': 'فيديو MP4 · H.264 · 30 إطارًا/ث',
  'MOV · ProRes 4444 · Alpha · 30 fps':
      'MOV · ProRes 4444 · شفافية · 30 إطارًا/ث',
  'PNG frame sequence · ZIP · 30 fps': 'إطارات PNG · ملف ZIP · 30 إطارًا/ث',
  'Transparent background: choose MOV for Final Cut or PNG frames. MP4 does not preserve transparency.': 'خلفية شفافة: اختر MOV لـFinal Cut أو إطارات PNG. صيغة MP4 لا تحفظ الشفافية.',
  'Font imported': 'تم استيراد الخط',
  'Import original font (TTF / OTF)': 'استيراد الخط الأصلي (TTF / OTF)',
  'Camera end must follow its start.':
      'يجب أن تكون نهاية حركة الكاميرا بعد بدايتها.',
  'Add Scene': 'إضافة مشهد',
  'Delete Scene': 'حذف المشهد',
  'Duplicate Scene': 'تكرار المشهد',
  'Preview Scene': 'معاينة المشهد',
  'Save as Template': 'حفظ كقالب',
  'Play': 'تشغيل',
  'Pause': 'إيقاف مؤقت',
  'Stop Preview': 'إيقاف المعاينة',
  'Back to editor': 'العودة للمحرر',
  'Add background music': 'إضافة موسيقى الخلفية',
  'Add scene voiceover': 'إضافة تعليق صوتي للمشهد',
  'Timeline Zoom In': 'تكبير التايملاين',
  'Timeline Zoom Out': 'تصغير التايملاين',
  'Zoom In': 'تكبير',
  'Zoom Out': 'تصغير',
  'Zoom to Fit': 'ملاءمة العرض',
  'Zoom to Selection': 'تكبير التحديد',
  'Align Left': 'محاذاة لليسار',
  'Align Center': 'توسيط',
  'Move to Top': 'نقل للأعلى',
  'Move to Bottom': 'نقل للأسفل',
  'Lock / unlock': 'قفل / فتح',
  'Show / hide': 'إظهار / إخفاء',
  'Rename': 'إعادة تسمية',
  'Rename library item': 'إعادة تسمية عنصر المكتبة',
  'Name': 'الاسم',
  'Enter a name': 'أدخل اسمًا',
  'Manage {name}': 'إدارة {name}',
  'Startup failed: {error}': 'تعذر بدء التطبيق: {error}',
  'Recovery save failed: {error}': 'تعذر حفظ نسخة الاستعادة: {error}',
  'Audio: {error}': 'الصوت: {error}',
};

extension AppTranslation on BuildContext {
  String tr(String key, [Map<String, Object> arguments = const {}]) {
    var text = Localizations.maybeLocaleOf(this)?.languageCode == 'ar'
        ? arabicStrings[key] ?? key
        : key;
    for (final entry in arguments.entries) {
      text = text.replaceAll('{${entry.key}}', entry.value.toString());
    }
    return text;
  }
}

/// Const-friendly localized static interface text. User content uses Text.
class LText extends StatelessWidget {
  const LText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
  });
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  @override
  Widget build(BuildContext context) => Text(
    context.tr(data),
    style: style,
    textAlign: textAlign,
    maxLines: maxLines,
    overflow: overflow,
    softWrap: softWrap,
  );
}
