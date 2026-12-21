import 'speech_relations.dart';
import 'transfer_intent.dart';

enum SceneRelation { orbit, sequence, descent, measurement }

final _cues = {
  SceneRelation.orbit: RegExp(
    r' (?:orbits?|revolves? around|[تي]دور .+? حول|يدوران حول) ',
  ),
  SceneRelation.sequence: RegExp(
    r' (?:queue|pipeline|stages|steps|then|طابور|مراحل|خطوات|ثم|بالتتابع) ',
  ),
  SceneRelation.descent: RegExp(
    r' (?:falls?|falling|drops?|descends?|[يت]سقط|[يت]هبط|هطول|نزول) ',
  ),
  SceneRelation.measurement: RegExp(
    r' (?:frequency|amplitude|wavelength|period|تردد|التردد|سعة|ذبذبات|طول الموجة) ',
  ),
};

/// Keep a specific spatial verb when "then" only introduces its clause.
SceneRelation? sceneRelation(String narration) {
  final text = normalizeSpeech(narration);
  final words = ' ${text.replaceAll(RegExp('[^a-z0-9ء-ي]+'), ' ').trim()} ';
  if (uncertainSpeech(text) ||
      uncertainSpeech(words) ||
      RegExp(r' (?:unless|may|ربما|قد|ما) ').hasMatch(words)) {
    return null;
  }
  final matches = _cues.keys
      .where((key) => _cues[key]!.hasMatch(words))
      .toSet();
  if (matches.length > 1 &&
      !_cues[SceneRelation.sequence]!.hasMatch(
        words.replaceAll(RegExp(r' (?:ثم|then) '), ' '),
      )) {
    matches.remove(SceneRelation.sequence);
  }
  return matches.length == 1 ? matches.single : null;
}
