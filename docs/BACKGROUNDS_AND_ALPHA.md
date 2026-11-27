# الخلفيات والتصدير الشفاف — MBSketch 0.2.0

1. افتح **Project Settings → Canvas background**.
2. اختر **Transparent** ثم **Apply**.
3. من **Export** اختر **MOV · ProRes 4444 · Alpha · 30 fps**.
4. استورد ملف MOV في Final Cut وضعه فوق فيديو أو خلفية أخرى.

الاختيار الافتراضي **Default board** يحافظ على WhiteBoard / Blackboard / Greenboard الحالية، بما فيها المشاريع القديمة. الخلفية تُحفظ داخل ملف المشروع وتشارك نفس محرك الرسم في المحرر والمعاينة والتصدير.

مربعات الشفافية تظهر داخل الواجهة فقط ولا تدخل في الملف. الشفافية تخص خلفية اللوحة؛ الأجزاء البيضاء المرسومة داخل SVG أو الصورة نفسها لا تُحذف. الانتقالات مع الخلفية الشفافة تمسح المحتوى تدريجيًا بدل إضافة مستطيل أبيض؛ انتقالات الوضع الافتراضي لم تتغير.

خيار **PNG frame sequence** يحفظ ألفا كذلك. MP4/H.264 لا يحتفظ بالشفافية، لذلك لا يُعرض عند اختيار خلفية شفافة. MOV متاح في نسخة الماك والتطبيقات الأصلية المدعومة؛ على الويب استخدم PNG أو انقل المشروع لنسخة الماك. ملفات ProRes عادة أكبر من MP4.

الخلفيات المتاحة: لون ثابت، Notebook، Graph paper، Cream، Chalkboard، Soft gradient، Warm white، Blueprint، Kraft، Dark، Linen. الأنماط متجهية بارتفاع تصميم 720 وحدة للحفاظ على النسب بين المعاينة والتصدير، والشبكات تبقى مربعة في الأبعاد الرأسية والمربعة أيضًا.

## Verification

- ProjectSettings migration/defaults, copyWith and serialization tested for every background.
- Transparent preview/export transitions and semi-transparent pixels tested.
- PNG ZIP decoded and checked for alpha without checkerboard contamination.
- Real FFmpeg MOV encoded at 1920×1080/30 fps, ProRes 4444, and decoded to inspect alpha and RGB.
- The bundled macOS FFmpegKit library was also invoked directly using the raw RGBA input and ProRes options; decoded background alpha=0 and half-opacity red alpha=129/255, RGB=255/0/0.
- Native settings UI inspected; the dialog was cancelled, preserving the user's current project settings. Recovery backup: artifacts/before-background-review-recovery.mbsketch.
- Final Cut import/compositing itself has not been exercised. Codec suitability follows Apple's documentation; no pixel-identical comparison with Inkplainer's browser renderer is claimed.

Sources: [Inkplainer background presets](https://github.com/NadirWeb-App/Inkplainer-OS), [Apple ProRes alpha support](https://support.apple.com/en-us/101763), [FFmpeg ProRes encoder](https://ffmpeg.org/ffmpeg-codecs.html#ProRes).
