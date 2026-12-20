import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/color_work.dart';
import 'package:mbsketch/core/rendering/object_guides.dart';
import 'package:mbsketch/core/rendering/trace_finish.dart';
import 'package:mbsketch/core/rendering/voice_clock.dart';
import 'package:mbsketch/core/rendering/wrist_motion.dart';

WristMotion line(double speed, double? pressure) => WristMotion.track(
  1,
  (t) => (point: Offset(t * speed, 0), pressure: pressure),
  articulated: true,
  mechanics: true,
);

void main() {
  test('only an explicit sync upgrades an adaptive finish once', () {
    final original = Graphic(
      svg: '<svg/>',
      sourceJson: {
        traceFinishKey: true,
        adaptiveColorKey: true,
        handJointsKey: true,
      },
    );
    final sync = enableNarratedColor(original);
    expect(sync.sourceJson[handMechanicsKey], true);
    expect(original.sourceJson.containsKey(handMechanicsKey), false);
    expect(enableNarratedColor(sync), same(sync));
    final other = Graphic(svg: '<svg/>');
    expect(enableNarratedColor(other), same(other));
  });

  test('pressure closes opposing fingers even at identical speed', () {
    final firm = line(220, .95).jointsAt(.6)!;
    final soft = line(220, .2).jointsAt(.6)!;
    expect(firm.index, lessThan(soft.index));
    expect(firm.thumb, greaterThan(soft.thumb));
    expect(firm.middle, lessThan(soft.middle));
  });

  test('velocity changes the grip for explicit and inferred pressure', () {
    for (final pressure in <double?>[.65, null]) {
      final slow = line(35, pressure), fast = line(950, pressure);
      expect(fast.jointsAt(.7)!.index, greaterThan(slow.jointsAt(.7)!.index));
      expect(fast.at(.7).angle.abs(), greaterThan(slow.at(.7).angle.abs()));
    }
  });

  test('wrist follows a reversal and settles without frame history', () {
    final track = WristMotion.track(
      1,
      (t) => (point: Offset(0, 500 * (t - .5).abs()), pressure: .8),
      articulated: true,
      mechanics: true,
    );
    expect(track.at(.5).angle, isNegative);
    expect(track.at(.65).angle, isPositive);
    final clock = VoiceClock.read({
      'spans': [
        [0, .45],
        [.8, 1.35],
      ],
    }, 1.35)!;
    final pose = track.jointsAt(clock.spokenAt(.48));
    track.jointsAt(.99);
    expect(track.jointsAt(clock.spokenAt(.78)), pose);
    for (final t in [0.0, 1.0]) {
      expect(track.at(t), restingWrist);
      expect(track.jointsAt(t), (
        index: 0.0,
        thumb: 0.0,
        middle: 0.0,
        wrist: 0.0,
      ));
    }
  });

  test('release reduces contact and stays inside tested rig limits', () {
    final track = WristMotion.track(
      1,
      (t) => (point: Offset(t * 1000, t * 300), pressure: t < .75 ? 1.0 : 0.0),
      articulated: true,
      mechanics: true,
      liftSeconds: .25,
    );
    expect(track.jointsAt(.87)!.index, greaterThan(track.jointsAt(.6)!.index));
    for (var i = 0; i <= 96; i++) {
      final p = track.jointsAt(i / 96)!;
      if (i > 0) {
        final previous = track.jointsAt((i - 1) / 96)!;
        expect((p.index - previous.index).abs(), lessThan(.035));
      }
      expect(p.index.abs(), lessThanOrEqualTo(.225));
      expect(p.thumb.abs(), lessThanOrEqualTo(.18));
      expect(p.middle.abs(), lessThanOrEqualTo(.15));
      expect(p.wrist.abs(), lessThanOrEqualTo(.11));
    }
  });

  test('legacy flag ignores all pressure data', () {
    final legacy = WristMotion.sample(
      1,
      (t) => Offset(t * 240, 0),
      articulated: true,
    );
    final track = WristMotion.track(
      1,
      (t) => (point: Offset(t * 240, 0), pressure: t),
      articulated: true,
      mechanics: false,
    );
    for (var i = 0; i <= 24; i++) {
      expect(track.at(i / 24), legacy.at(i / 24));
      expect(track.jointsAt(i / 24), legacy.jointsAt(i / 24));
    }
  });
}
