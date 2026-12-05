import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/export_destination.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/platform_export/data/export_delivery.dart';
import 'package:mbsketch/features/platform_export/presentation/platform_destination/platform_export_cubit.dart';

void main() {
  test(
    'preparation can select its completed version while choices stay locked',
    () async {
      final cubit = PlatformExportCubit();
      addTearDown(cubit.close);
      final binding = bindOutput(DoodleProject(), ExportDestination.all.first);
      final key = binding.destination.sizeKey;
      cubit.toggle(binding.destination.id);
      cubit.choose(key, 'reviewed');
      final gate = Completer<bool>();
      final pending = cubit.prepare([binding], (_) async {
        final approved = await gate.future;
        if (approved) cubit.choose(key, 'approved');
        return approved;
      });
      cubit.mode(false);
      cubit.toggle(binding.destination.id);
      expect(cubit.state.platforms, isTrue);
      expect(cubit.state.selected, {binding.destination.id});
      gate.complete(true);
      await pending;
      expect(cubit.state.preferred[key], 'approved');
      expect(cubit.state.preparing, isFalse);
    },
  );

  test(
    'retained callbacks after dismissal cannot change a closed session',
    () async {
      final cubit = PlatformExportCubit();
      final binding = bindOutput(DoodleProject(), ExportDestination.all.first);
      cubit.toggle(binding.destination.id);
      cubit.choose(binding.destination.sizeKey, 'reviewed');
      final before = cubit.state;
      await cubit.close();

      expect(() => cubit.mode(false), returnsNormally);
      expect(() => cubit.toggle(binding.destination.id), returnsNormally);
      expect(
        () => cubit.choose(binding.destination.sizeKey, 'late'),
        returnsNormally,
      );
      await cubit.prepare([
        binding,
      ], (_) async => fail('Closed session started work'));
      expect(cubit.state, same(before));
    },
  );

  test(
    'dismissal during preparation ignores late selection and stops the batch',
    () async {
      final cubit = PlatformExportCubit();
      final binding = bindOutput(DoodleProject(), ExportDestination.all.first);
      final gate = Completer<bool>();
      var calls = 0;
      final pending = cubit.prepare([binding, binding], (_) async {
        calls++;
        final approved = await gate.future;
        if (approved) cubit.choose(binding.destination.sizeKey, 'late');
        return approved;
      });
      final before = cubit.state;
      await cubit.close();
      gate.complete(true);
      await pending;
      expect(calls, 1);
      expect(cubit.state, same(before));
      expect(cubit.state.preferred, isEmpty);
    },
  );

  for (final failed in [false, true]) {
    test(
      '${failed ? 'failure' : 'cancellation'} releases preparation for retry',
      () async {
        final cubit = PlatformExportCubit();
        addTearDown(cubit.close);
        final binding = bindOutput(
          DoodleProject(),
          ExportDestination.all.first,
        );
        cubit.choose(binding.destination.sizeKey, 'reviewed');
        var calls = 0;
        final pending = cubit.prepare([binding, binding], (_) async {
          calls++;
          if (failed) throw StateError('Preparation failed');
          return false;
        });
        if (failed) {
          await expectLater(pending, throwsStateError);
        } else {
          await pending;
        }
        expect(calls, 1);
        expect(cubit.state.preparing, isFalse);
        expect(cubit.state.preferred[binding.destination.sizeKey], 'reviewed');
        await cubit.prepare([binding], (_) async {
          calls++;
          cubit.choose(binding.destination.sizeKey, 'approved');
          return true;
        });
        expect(calls, 2);
        expect(cubit.state.preferred[binding.destination.sizeKey], 'approved');
      },
    );
  }
}
