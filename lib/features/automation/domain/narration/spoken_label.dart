/// Technical titles are often narrated as spelled-out initials in either
/// language. Only infer initials for short title-case names or uppercase IDs.
Iterable<String> spokenLabel(String label) sync* {
  yield label;
  final initials = RegExp(r'^[A-Z]{2,6}$').hasMatch(label)
      ? label
      : RegExp(r'^[A-Z][a-z]+(?: [A-Z][a-z]+){2,5}$').hasMatch(label)
      ? label.split(' ').map((w) => w[0]).join()
      : null;
  if (initials == null) return;
  if (initials != label) yield initials;
  yield initials.split('').join(' ');
  final arabic = initials
      .split('')
      .map((letter) => _letters[letter.codeUnitAt(0) - 65]);
  yield arabic.join(' ');
  yield arabic.join();
}

const _letters = [
  'اي',
  'بي',
  'سي',
  'دي',
  'اي',
  'اف',
  'جي',
  'اتش',
  'اي',
  'جاي',
  'كي',
  'ال',
  'ام',
  'ان',
  'او',
  'بي',
  'كيو',
  'ار',
  'اس',
  'تي',
  'يو',
  'في',
  'دبليو',
  'اكس',
  'واي',
  'زد',
];
