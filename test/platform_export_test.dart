import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/export_destination.dart';
import 'package:mbsketch/features/output_variants/domain/output_composition.dart';
import 'package:mbsketch/features/platform_export/data/export_delivery.dart';
import 'package:mbsketch/features/platform_export/presentation/platform_destination/platform_export_cubit.dart';

DoodleProject source() => DoodleProject(
  scenes: [
    Scene(
      graphics: [
        Graphic(
          id: 'a',
          text: 'العربية English',
          width: 150,
          height: 100,
          duration: 2,
          delay: 1,
        ),
      ],
    ),
  ],
);
void main() {
  test('stale and deleted explicit choices cannot overwrite another review candidate', () {
    final p = source();
    final oldA = fitOutput(p, 1080, 1920).renamed('Manual A');
    final oldB = fitOutput(p, 1080, 1920).renamed('Manual B');
    final changed = p.copyWith(
      scenes: [
        p.scenes.single.copyWith(
          graphics: [p.scenes.single.graphics.single.copyWith(duration: 3)],
        ),
      ],
    );
    final current = fitOutput(changed, 1080, 1920);
    final saved = changed.copyWith(outputVariants: [oldA, oldB, current]);
    final before = saved.encode();
    final d = ExportDestination.all[1];
    expect(bindOutput(saved, d).variant?.id, current.id);
    final stale = bindOutput(saved, d, preferredId: oldB.id);
    expect(stale.ready, false);
    expect(stale.status, OutputBindingStatus.stale);
    expect(stale.variant?.id, oldB.id);
    expect(bindOutput(saved, d, preferredId: 'removed').variant, isNull);
    expect(availableOutputs(saved, d).length, 3);
    expect(matchingOutputs(saved, d).length, 1);
    expect(
      () => resolveDeliveries(saved, [d], 120, preferred: {d.sizeKey: oldB.id}),
      throwsA(isA<OutputValidationFailure>()),
    );
    expect(saved.encode(), before);
  });

  test(
    'delivery rate changes are bounded and exact source time bases survive',
    () {
      for (final rate in VideoRate.values) {
        final settings = ProjectSettings(videoRate: rate);
        expect(ExportDestination.all.first.rate(settings), rate);
        expect(ExportDestination.all.last.rate(settings), rate);
        expect(
          ExportDestination.all[2].rate(settings),
          rate.fps < 30 ? VideoRate.standard : rate,
        );
      }
    },
  );
  test('platform export rejects transparency without mutating the source', () {
    final p = source().copyWith(
      settings: const ProjectSettings(
        boardBackground: BoardBackground.transparent,
      ),
    );
    final before = p.encode();
    expect(
      () => resolveDeliveries(p, [ExportDestination.all.first], 1),
      throwsA(isA<OutputValidationFailure>()),
    );
    expect(p.encode(), before);
  });

  test(
    'original aspect exports without preparation and preserves document',
    () {
      final p = source(), before = p.encode();
      final delivery = resolveDeliveries(p, [
        ExportDestination.all.first,
      ], 120).single;
      expect(delivery.bindings.single.original, true);
      final derived = delivery.project(p);
      expect(derived.settings.videoWidth, 1920);
      expect(derived.scenes.single.graphics.single.id, 'a');
      expect(derived.scenes.single.graphics.single.duration, 2);
      expect(derived.scenes.single.graphics.single.delay, 1);
      expect(p.encode(), before);
    },
  );
  test('vertical compositions require approval and identical encodings share one delivery', () {
    final p = source();
    expect(
      () => resolveDeliveries(p, ExportDestination.all, 120),
      throwsA(isA<OutputValidationFailure>()),
    );
    final portrait = fitOutput(p, 1080, 1920);
    final saved = p.copyWith(outputVariants: [portrait]);
    final deliveries = resolveDeliveries(saved, ExportDestination.all, 120);
    expect(deliveries.length, 4);
    expect(
      deliveries
          .singleWhere((d) => d.bindings.length == 2)
          .bindings
          .map((b) => b.destination.id),
      ['instagram-reels', 'facebook-reels'],
    );
    expect(saved.outputVariants.single.id, portrait.id);
  });
  test('manual version choice is retained and a stale choice cannot silently fall back', () {
    final p = source(), first = fitOutput(source(), 1080, 1920);
    final a = fitOutput(p, 1080, 1920), b = fitOutput(p, 1080, 1920);
    final saved = p.copyWith(outputVariants: [a, b]);
    final destination = ExportDestination.all[1];
    expect(bindOutput(saved, destination, preferredId: b.id).variant?.id, b.id);
    expect(bindOutput(saved, destination, preferredId: first.id).ready, false);
    final changed = saved.copyWith(scenes: [Scene(graphics: [])]);
    expect(bindOutput(changed, destination, preferredId: b.id).ready, false);
  });
  test('Shorts boundary does not shorten or reject other destinations', () {
    final p = source();
    final saved = p.copyWith(outputVariants: [fitOutput(p, 1080, 1920)]);
    expect(
      resolveDeliveries(saved, [ExportDestination.all[1]], 180),
      hasLength(1),
    );
    expect(
      () => resolveDeliveries(saved, [ExportDestination.all[1]], 180.01),
      throwsA(isA<OutputValidationFailure>()),
    );
    expect(
      resolveDeliveries(saved, [ExportDestination.all[3]], 900),
      hasLength(1),
    );
  });
  test('session retains selections across modes, serializes preparation and cancellation', () async {
    final cubit = PlatformExportCubit();
    cubit.toggle('shorts');
    cubit.mode(false);
    cubit.mode(true);
    expect(cubit.state.selected, {'shorts'});
    final gate = Completer<bool>();
    var calls = 0;
    final binding = bindOutput(source(), ExportDestination.all.first);
    final future = cubit.prepare([binding, binding], (_) {
      calls++;
      return gate.future;
    });
    cubit.toggle('youtube');
    await cubit.prepare([binding], (_) async {
      calls++;
      return true;
    });
    expect(calls, 1);
    expect(cubit.state.selected, {'shorts'});
    gate.complete(false);
    await future;
    expect(cubit.state.preparing, false);
    expect(calls, 1);
    await cubit.close();
  });
}
