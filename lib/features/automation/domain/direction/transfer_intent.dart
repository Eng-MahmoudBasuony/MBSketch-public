enum TransferIntent { upload, download }

enum SubjectRole { client, server, file }

String normalizeSpeech(String text) => text
    .toLowerCase()
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(RegExp(r'[ـً-ْٰ]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا');

SubjectRole? subjectRole(String name) {
  final key = normalizeSpeech(name.trim());
  if (const {
    'laptop',
    'computer',
    'client',
    'العميل',
    'حاسوب',
    'الحاسوب',
    'لابتوب',
    'عميل',
    'pc',
    'كمبيوتر',
  }.contains(key)) {
    return SubjectRole.client;
  }
  if (const {'server', 'الخادم', 'خادم', 'سيرفر'}.contains(key)) {
    return SubjectRole.server;
  }
  if (const {
        'file',
        'photo',
        'image',
        'ملف',
        'صورة',
        'الملف',
        'الصورة',
      }.contains(key) ||
      RegExp(r'\.(jpg|jpeg|png|pdf|zip|txt)$').hasMatch(key)) {
    return SubjectRole.file;
  }
  return null;
}

/// Only explicit transfers. Requests, questions and conflicting endpoints
/// leave the authored drawing intact.
TransferIntent? transferIntent(String line) {
  final text = normalizeSpeech(line);
  if (RegExp(
    r'[؟?]|(?:^|\s)(?:لا|لم|لن|ليس|not|never|no|don.t|doesn.t|requests?|commands?|امر|يطلب|طلب|رد|تاكيد|يرد|بدون)(?:\s|$)',
  ).hasMatch(text)) {
    return null;
  }
  const client =
      '(?:العميل|حاسوبك|الحاسوب|الكمبيوتر|client|computer|laptop|pc)';
  const server = '(?:الخادم|server)';
  bool directed(String from, String to) =>
      RegExp('(?:من |from (?:the )?)$from (?:الي |to (?:the )?)$to(?![a-zء-ي])')
          .hasMatch(text);
  final up =
      directed(client, server) ||
      RegExp(r'\bupload(s|ing|ed)?\b|عند الرفع|يرفع|نرفع|رفع الملف')
          .hasMatch(text);
  final down =
      directed(server, client) ||
      RegExp(r'\bdownload(s|ing|ed)?\b|عند التحميل|ينزل الملف|تحميل الملف')
          .hasMatch(text);
  if (up == down ||
      !RegExp(
        r'تنتقل|ينتقل|ينقل|ترسل|يرسل|نرسل|يرفع|نرفع|ينزل|تحميل الملف|رفع الملف|نقل الملف|\b(?:upload|download|transfer|send|move|travel)',
      ).hasMatch(text)) {
    return null;
  }
  return up ? TransferIntent.upload : TransferIntent.download;
}
