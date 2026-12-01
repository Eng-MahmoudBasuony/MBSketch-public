/// Recognize explicit cardinal scene counts; numbered scene headings are not
/// counts. The visible count selector is authoritative when prose is ambiguous.
int? referenceSceneCount(String script) {
  var text = script.toLowerCase();
  const digits = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < digits.length; i++) {
    text = text.replaceAll(digits[i], '$i');
  }
  final counts = <int>{};
  final numbers = {
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'واحد': 1,
    'اثنين': 2,
    'اتنين': 2,
    'ثلاثة': 3,
    'ثلاث': 3,
    'تلات': 3,
    'تلاتة': 3,
    'أربعة': 4,
    'اربعة': 4,
    'أربع': 4,
    'خمسة': 5,
    'خمس': 5,
    'ستة': 6,
    'ست': 6,
  };
  for (final match in RegExp(
    r'\b(\d+|one|two|three|four|five|six)\s+(?:separate\s+)?scenes?\b',
  ).allMatches(text)) {
    counts.add(int.tryParse(match[1]!) ?? numbers[match[1]]!);
  }
  for (final match in RegExp(
    r'(?:^|\s)(\d+|ثلاثة|ثلاث|تلاتة|تلات|أربعة|اربعة|أربع|خمسة|خمس|ستة|ست)\s+مشاهد(?:\s|[،,.!؟]|$)',
  ).allMatches(text)) {
    counts.add(int.tryParse(match[1]!) ?? numbers[match[1]]!);
  }
  if (RegExp(r'(?:^|\s)مشهد(?:ين|ان)(?:\s|[،,.!؟]|$)').hasMatch(text)) {
    counts.add(2);
  }
  if (RegExp(r'مشهد\s+واحد').hasMatch(text)) counts.add(1);
  return counts.length == 1 ? counts.single : null;
}
