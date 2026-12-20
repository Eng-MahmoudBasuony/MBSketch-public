import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/natural_lift.dart';
import 'package:mbsketch/core/rendering/pen_transfer.dart';
import 'package:mbsketch/core/rendering/wrist_motion.dart';

void main() {
  test('lift starts and ends with no speed or acceleration discontinuity', () {
    const h = .00001;
    for (final t in [0.0, .045, .235, .28, .72, .765, .955, 1.0]) {
      double acceleration(double x) =>
          (transferProgress(x + h) -
              2 * transferProgress(x) +
              transferProgress(x - h)) /
          (h * h);
      expect(acceleration(t - h), closeTo(acceleration(t + h), .004));
    }
    expect(transferProgress(0), 0);
    expect(transferProgress(1), 1);
    for (int i = 0; i < 1000; i++) {
      final t = i / 1000;
      expect(transferProgress(t), lessThan(transferProgress(t + .001)));
      expect(transferProgress(t) + transferProgress(1 - t), closeTo(1, 1e-10));
    }
  });

  test('flight profile respects the same voice window and contact points', () {
    const a = (point: Offset(25, 45), scale: .72),
        b = (point: Offset(400, 45), scale: .55);
    PenTransfer plan(bool on) =>
        PenTransfer.plan(a, b, 1, 1.9, 960, 30, natural: on)!;
    final old = plan(false), next = plan(true);
    expect(next.lift, old.lift);
    expect(next.at(next.lift), a);
    expect(next.at(next.end), isNull);
    expect(next.at(next.end - 1e-8)!.point.dx, closeTo(b.point.dx, 1e-8));
    final mid = (next.lift + next.end) / 2;
    expect(next.at(mid)!.point.dy, lessThan(45));
    expect(next.at(mid)!.point.dx, closeTo(212.5, 1e-8));
    for (int i = 0; i <= 240; i++) {
      final time = 1 + i / 240;
      expect(next.paintTime(time), old.paintTime(time));
    }
    expect(liftEnvelope(.5, .06), lessThan(liftEnvelope(.5, .2)));
  });

  test(
    'finger lag follows pressure, settles and is independent of seek order',
    () {
      WristMotion track(double pressure) => WristMotion.track(
        1,
        (t) => (point: Offset(100 * t, 0), pressure: t > .8 ? 0.0 : pressure),
        articulated: true,
        mechanics: true,
        natural: true,
        liftSeconds: .2,
      );
      final firm = track(1), light = track(.1);
      final contact = firm.jointsAt(.6)!;
      final lift = firm.jointsAt(.92)!;
      expect(contact.index, lessThan(light.jointsAt(.6)!.index));
      expect(contact.thumb, greaterThan(light.jointsAt(.6)!.thumb));
      expect(lift.index, greaterThan(contact.index));
      expect(lift.thumb, lessThan(contact.thumb));
      expect(firm.jointsAt(1), firm.jointsAt(0));
      expect(firm.jointsAt(.6), contact);
      expect(firm.jointsAt(.92), lift);
      for (int i = 0; i <= 200; i++) {
        final j = firm.jointsAt(i / 200)!;
        expect(j.index.abs(), lessThanOrEqualTo(.225));
        expect(j.middle.abs(), lessThanOrEqualTo(.15));
        expect(j.wrist.abs(), lessThanOrEqualTo(.11));
      }
    },
  );
}
