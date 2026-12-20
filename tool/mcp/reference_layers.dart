/// Shared authoring helpers for the gallery fixture.
const ink = '#102443', accent = '#087f84', detail = '#DC592A';
Map _layer(
  String kind,
  String value,
  int x,
  int y,
  int width,
  int height,
  String color,
) => {
  'kind': kind,
  'value': value,
  'x': x,
  'y': y,
  'width': width,
  'height': height,
  'color': color,
  'seconds': .5,
};
Map text(String value, int x, int y, int w, int h, [String color = ink]) =>
    _layer('text', value, x, y, w, h, color);
Map path(String value, int x, int y, int w, int h, [String color = ink]) =>
    _layer('path', value, x, y, w, h, color);
