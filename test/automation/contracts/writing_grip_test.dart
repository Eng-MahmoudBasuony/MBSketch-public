import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/hand_rig.dart';
import 'package:mbsketch/core/rendering/letter_strokes.dart';
import 'package:mbsketch/core/rendering/tap_clearance.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final id in [0, 1, 2, 3]) {
    test(
      'writing hand $id preserves nib, wrist proportions and original mesh',
      () {
        final rig = HandRig.resolve(id, HandRig.template(id)!.profile.size)!;
        final original = Float32List.fromList(rig.coordinates);
        final rest = WritingGrip.positions(rig, rig.coordinates);
        expect(rest.take(2), original.take(2));
        expect(rest.every((v) => v.isFinite), isTrue);
        final last = rest.length - 2;
        final shift = Offset(
          rest[last] - original[last],
          rest[last + 1] - original[last + 1],
        );
        expect(shift.distance, greaterThan(0));
        expect(rest[last - 2] - original[last - 2], closeTo(shift.dx, .001));
        expect(rest[last - 1] - original[last - 1], closeTo(shift.dy, .001));
        const pose = (index: .05, thumb: .03, middle: .02, wrist: .04);
        final moved = WritingGrip.positions(rig, rig.positions(pose));
        expect(moved.take(2), original.take(2));
        expect(moved, isNot(orderedEquals(rest)));
        expect(
          WritingGrip.positions(rig, rig.positions(pose)),
          orderedEquals(moved),
        );
        expect(rig.coordinates, orderedEquals(original));
      },
    );
  }

  test('a deferred Arabic dot is seekable across its lift without changing the clock', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final art = await store.load(
      Graphic(
        text: 'تردد الصوت',
        font: 'Noto Sans Arabic',
        fontSize: 65,
        sourceJson: const {writingKey: automaticGuide},
      ),
    );
    final motion = art.writing!;
    expect(motion.hasTaps, isTrue);
    final values = [for (var i = 0; i <= 300; i++) motion.nearTap(i / 300)];
    expect(values, contains(true));
    expect(values, contains(false));
    for (var i = 300; i >= 0; i--) {
      expect(motion.lifted.nearTap(i / 300), values[i]);
    }
  });
}
