const outline = 'M 5 5 L 95 5 L 95 60 L 5 60 Z';
const paint = {'color': '#64C9F5', 'path': outline};
Map<String, Object> subject(String label, int x) => {
  'kind': 'sketch',
  'value': label,
  'x': x,
  'y': 10,
  'width': 100,
  'height': 80,
  'color': '#282554',
  'seconds': 3,
  'strokes': [
    outline,
    'M 10 10 L 90 10 L 90 55 L 10 55 Z',
    'M 5 60 L 1 75 L 99 75 L 95 60',
  ],
  'fills': [paint],
};

Map<String, Object> scene(List layers) => {
  'name': 'demo',
  'zoom': 1,
  'hold': 0,
  'layers': layers,
};
