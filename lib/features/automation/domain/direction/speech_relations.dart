import '../narration/video_script.dart';
import 'transfer_intent.dart';

typedef SpeechLink = ({int from, int to, int line});

final _verbs = RegExp(
  r'(?:^| )(sends?|forwards?|calls?|queries|contacts?|connects to|depends on|replies|responds|يرسل|ترسل|يتصل|يستدعي|يعتمد|يرد|يجيب)(?= |$)',
);
final _unsafe = RegExp(
  r"[؟?]|(?:^| )(?:not|never|no|without|if|لا|لم|لن|ليس|اذا|بدون|هل)(?= |$)|n['’]t ",
);

bool uncertainSpeech(String text) => _unsafe.hasMatch(text);

Iterable<String> speechAliases(String name) sync* {
  final key = normalizeSpeech(name.trim());
  yield key;
  switch (subjectRole(key)) {
    case SubjectRole.client:
      yield* ['client', 'العميل'];
    case SubjectRole.server:
      yield* ['server', 'الخادم'];
    case SubjectRole.file:
      yield* ['اسم الملف', 'filename'];
    case null:
      if (key == 'stor') yield* ['امر التخزين', 'store command'];
      if (RegExp(r'^(?:\d{3} )?ready$').hasMatch(key)) {
        yield* ['مستعد', 'ready'];
      }
  }
}

List<int>? _mentions(String sentence, Map<int, String> names) {
  final positions = <int, int>{};
  for (final entry in names.entries) {
    for (final alias in speechAliases(entry.value)) {
      final pattern = RegExp('(?:^| )(?:و)?(${RegExp.escape(alias)})(?= |\$)');
      final match = pattern.firstMatch(sentence);
      if (match == null) continue;
      if (positions[match.end] != null && positions[match.end] != entry.key) {
        return null;
      }
      positions[match.end] = entry.key;
      break;
    }
  }
  return [for (final end in positions.keys.toList()..sort()) positions[end]!];
}

/// Resolve only named layers. Implicit recipients require a previously
/// established pair in this scene. A new pair replaces the old context.
List<SpeechLink> speechRelations(
  List<ScriptLine> lines,
  Map<int, String> names,
) {
  final links = <SpeechLink>[];
  var pair = <int>[];
  var end = 0;
  for (final (line, cue) in lines.indexed) {
    end += cue.layers;
    final text = normalizeSpeech(cue.text).replaceAll(RegExp('[،,؛;!]'), ' ');
    if (uncertainSpeech(text)) {
      pair = [];
      continue;
    }
    for (final part in text.split(RegExp(r'\.(?: |$)'))) {
      final sentence = part.trim().replaceAll(RegExp(r' +'), ' ');
      final nodes = _mentions(sentence, names);
      if (nodes == null || nodes.any((i) => i >= end)) {
        pair = [];
        continue;
      }
      final verbs = _verbs.allMatches(sentence);
      if (verbs.isEmpty &&
          RegExp(r'(?:^| )(بين|between) ').hasMatch(sentence)) {
        pair = nodes.length == 2 ? nodes : [];
        continue;
      }
      if (verbs.length != 1 || nodes.isEmpty) continue;
      final verb = verbs.single;
      final from = nodes.first;
      final prefix = _mentions(sentence.substring(0, verb.start), names);
      if (prefix == null ||
          prefix.length > 1 ||
          (prefix.isEmpty && !RegExp('[ء-ي]').hasMatch(verb[1]!))) {
        continue;
      }
      final target = RegExp(r' (?:to|الي|علي|on) ').firstMatch(sentence);
      final explicit = target != null;
      if (target != null) {
        final recipients = _mentions(sentence.substring(target.end), names);
        if (recipients == null ||
            recipients.length != 1 ||
            recipients.single != nodes.last) {
          continue;
        }
      }
      final implicit =
          RegExp(r'^(?:send|forward|repl|respond|يرسل|ترسل|يرد|يجيب)')
              .hasMatch(verb[1]!) &&
          pair.contains(from) &&
          !explicit &&
          !nodes.contains(pair.firstWhere((n) => n != from));
      final to = implicit ? pair.firstWhere((n) => n != from) : nodes.last;
      if (!implicit &&
          !explicit &&
          RegExp(r'^(?:send|forward|يرسل|ترسل)').hasMatch(verb[1]!)) {
        continue;
      }
      if (from == to || (!implicit && nodes.length > 2 && !explicit)) continue;
      final payload = nodes.sublist(1, nodes.length - (implicit ? 0 : 1));
      if (payload.length > 2 ||
          (payload.length == 2 &&
              !RegExp(r' (?:with|ومعه) ').hasMatch(sentence))) {
        continue;
      }
      void add(int a, int b) {
        if (!links.any((e) => e.from == a && e.to == b)) {
          links.add((from: a, to: b, line: line));
        }
      }

      if (payload.isEmpty) {
        add(from, to);
      } else {
        add(from, payload.first);
        add(payload.first, to);
        if (payload.length == 2) add(payload.first, payload.last);
      }
      pair = [from, to];
    }
  }
  return links;
}
