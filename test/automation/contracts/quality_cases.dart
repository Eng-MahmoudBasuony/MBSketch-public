typedef Layer = Map<String, Object>;

Layer _layer(
  String kind,
  String value,
  int x,
  int y,
  int w,
  int h,
  String color,
) => {
  'kind': kind,
  'value': value,
  'x': x,
  'y': y,
  'width': w,
  'height': h,
  'seconds': 1,
  'color': color,
};
Layer _label(String value, int x, int y, int w, [int h = 54]) =>
    _layer('text', value, x, y, w, h, '#162035');
Layer _draw(
  String value,
  int x,
  int y,
  int w,
  int h, [
  String color = '#2176ab',
]) => _layer('path', value, x, y, w, h, color);

const _box = 'M 5 5 L 185 5 L 185 105 L 5 105 Z';
const _arrow = 'M 2 16 L 74 16 M 58 4 L 74 16 L 58 28';
const _circle = 'M 5 75 C 5 168 145 168 145 75 C 145 1 5 1 5 75 Z';

enum QualityCase {
  orbit(
    'cinematic',
    960,
    540,
    'croppedCaption',
    'تدور الأرض حول الشمس في مدار بيضاوي وتكمل دورة كل عام',
  ),
  rain(
    'cartoon',
    540,
    960,
    'textOverlap',
    'يتكثف بخار الماء في السحب ثم تسقط القطرات على هيئة أمطار',
  ),
  queue(
    'realistic',
    960,
    540,
    'textOutsideBoard',
    'تنتظر المهام في طابور حتى ينتهي المعالج من تنفيذ المهمة الحالية',
  ),
  sound(
    'blueprint',
    540,
    540,
    null,
    'كلما زاد عدد ذبذبات الموجة في الثانية زاد تردد الصوت',
  );

  const QualityCase(
    this.style,
    this.width,
    this.height,
    this.issue,
    this.voice,
  );
  final String style, voice;
  final String? issue;
  final int width, height;

  List<Layer> get layers => switch (this) {
    orbit => [
      _label('مدار الأرض', 340, 28, 290, 64),
      _draw(
        'M 5 140 C 5 1 745 1 745 140 C 745 279 5 279 5 140 Z',
        105,
        135,
        750,
        280,
      ),
      _draw(_circle, 405, 190, 150, 170, '#ed8b22'),
      _draw('M 2 30 C 2 66 58 66 58 30 C 58 1 2 1 2 30 Z', 80, 245, 60, 66),
      _label('Earth', 45, 324, 158),
      _label('الشمس', 395, 418, 182),
    ],
    rain => [
      _label('دورة المياه', 115, 62, 320, 70),
      _draw(
        'M 55 145 C 0 145 0 60 72 60 C 92 0 218 0 224 67 C 311 53 311 145 245 145 Z',
        110,
        204,
        315,
        150,
      ),
      _draw(
        'M 30 4 L 4 67 M 102 4 L 76 67 M 174 4 L 148 67 M 246 4 L 220 67',
        145,
        389,
        250,
        70,
      ),
      _draw(
        'M 4 48 Q 55 4 105 48 Q 155 92 205 48 Q 255 4 305 48 Q 355 92 405 48',
        65,
        734,
        410,
        96,
      ),
      _label('هطول المطر', 122, 529, 296, 62),
      _label('Rainfall', 151, 540, 238, 54),
    ],
    queue => [
      _label('طابور المهام', 305, 32, 350, 68),
      for (final x in [80, 380, 680]) _draw(_box, x, 188, 190, 110),
      for (final x in [287, 587]) _draw(_arrow, x, 227, 76, 32, '#f38825'),
      _label('Input', 94, 333, 164),
      _label('Queue', 390, 333, 170),
      _label('Processor', 674, 333, 244),
    ],
    sound => [
      _label('تردد الصوت', 106, 58, 328, 65),
      _draw('M 4 90 L 456 90', 40, 221, 460, 180, '#788896'),
      _draw(
        'M 4 90 Q 42 1 80 90 Q 118 179 156 90 Q 194 1 232 90 Q 270 179 308 90 Q 346 1 384 90 Q 422 179 456 90',
        40,
        179,
        460,
        180,
      ),
      _label('Frequency', 124, 380, 292),
    ],
  };
}
