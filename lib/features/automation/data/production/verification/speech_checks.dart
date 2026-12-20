part of 'export_verification.dart';

const _rate = 16000;

extension _SpeechChecks on _Report {
  Future<void> speech(
    _Decode media,
    List<AudioRegion> regions,
    bool Function() current,
  ) async {
    final actual = await media.output.readAsBytes();
    final expected = await media.source.readAsBytes();
    final a = ByteData.sublistView(actual), b = ByteData.sublistView(expected);
    for (final region in regions) {
      if (!current()) throw const _Stale();
      final from = (region.start * _rate).round();
      final end = math.min(
        ((region.start + region.duration) * _rate).round(),
        expected.length ~/ 2,
      );
      if (end <= from || actual.length ~/ 2 < end - _rate * .02) {
        warn('truncatedAudio', seconds: region.start);
        continue;
      }
      // Compare samples at the intended timestamp, never after shifting
      // the output to maximize agreement. Allow for lossy AAC compression.
      double dot = 0, aa = 0, bb = 0;
      for (int i = from; i < math.min(end, actual.length ~/ 2); i++) {
        final x = a.getInt16(i * 2, Endian.little),
            y = b.getInt16(i * 2, Endian.little);
        dot += x * y;
        aa += x * x;
        bb += y * y;
      }
      checked++;
      if (bb == 0 ||
          aa == 0 ||
          dot / math.sqrt(aa * bb) < .9 ||
          aa / bb < .25 ||
          aa / bb > 4) {
        warn('audioMismatch', seconds: region.start);
      }
      await Future<void>.delayed(Duration.zero);
    }
  }
}
