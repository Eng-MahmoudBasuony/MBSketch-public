import 'quality_cases.dart';

extension QualityStoryboard on QualityCase {
  Map<String, Object> get args {
    final items = layers;
    return {
      'styleId': style,
      'scenes': [
        {'name': name, 'zoom': 1, 'hold': .65, 'layers': items},
      ],
      'narration': {
        'title': name,
        'voice': 'Majed',
        'scenes': [
          [
            {'text': voice, 'layers': items.length},
          ],
        ],
      },
    };
  }
}
