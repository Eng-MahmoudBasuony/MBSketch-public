/// Parse a complete color buffer only; partial/invalid edits never replace
/// the last valid draft color or silently allow Apply.
int? parseImageColor(String text) {
  final hex = text.trim().replaceFirst(RegExp(r'^#'), '');
  if (!RegExp(r'^(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(hex)) {
    return null;
  }
  final value = int.parse(hex, radix: 16);
  return hex.length == 6 ? value | 0xff000000 : value;
}
