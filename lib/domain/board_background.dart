/// Available drawing backgrounds for preview and export.
enum BoardBackground {
  board('White'),
  black('Black'),
  green('Green'),
  transparent('Transparent'),
  solid('Solid color'),
  notebook('Notebook'),
  graph('Graph paper'),
  cream('Cream'),
  chalk('Chalkboard'),
  softgrad('Soft gradient'),
  warmwhite('Warm white'),
  blueprint('Blueprint'),
  kraft('Kraft'),
  dark('Dark'),
  linen('Linen'),
  parchment('Branded paper'),
  quietPaper('Soft paper');

  const BoardBackground(this.label);
  final String label;
  static BoardBackground parse(Object? value) =>
      values.where((item) => item.name == value).firstOrNull ?? board;
}
