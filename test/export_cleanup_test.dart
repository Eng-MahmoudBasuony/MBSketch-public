import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/export_session/domain/export_artifact.dart';
import 'package:mbsketch/features/export_session/domain/export_delivery_result.dart';
import 'package:mbsketch/infrastructure/export_cancellation.dart';
import 'package:mbsketch/infrastructure/export_cleanup.dart';

void main() {
  test(
    'encoding and cancellation failures survive staging cleanup errors',
    () async {
      for (final primary in [StateError('encode failed'), ExportCancelled()]) {
        final cleanup = StateError('directory locked');
        await expectLater(
          cleanupExportStaging(
            primaryError: primary,
            removeStaging: () => Future.error(cleanup),
          ),
          throwsA(
            isA<ExportDeliveryFailure>()
                .having((failure) => failure.error, 'primary', same(primary))
                .having(
                  (failure) => failure.cleanupError,
                  'cleanup',
                  same(cleanup),
                ),
          ),
        );
      }
    },
  );

  test(
    'stage deletion waits for the encoder writer to actually exit',
    () async {
      final stopped = Completer<void>();
      final events = <String>[];
      final cleanup = cleanupExportStaging(
        stopEncoder: () {
          events.add('stop requested');
          return stopped.future;
        },
        removeStaging: () async {
          events.add('stage removed');
        },
      );
      expect(events, ['stop requested']);
      stopped.complete();
      await cleanup;
      expect(events, ['stop requested', 'stage removed']);
    },
  );

  test(
    'failed stop does not delete files still potentially owned by a writer',
    () async {
      final primary = ExportCancelled(),
          stopFailure = StateError('stop failed');
      var removed = false;
      await expectLater(
        cleanupExportStaging(
          primaryError: primary,
          stopEncoder: () => Future.error(stopFailure),
          removeStaging: () async {
            removed = true;
          },
        ),
        throwsA(
          isA<ExportDeliveryFailure>()
              .having((failure) => failure.error, 'primary', same(primary))
              .having(
                (failure) => failure.cleanupError,
                'stop',
                same(stopFailure),
              ),
        ),
      );
      expect(removed, isFalse);
    },
  );

  test(
    'legacy byte adapter exposes the original error, not a cleanup wrapper',
    () async {
      final primary = ExportCancelled();
      final wrapped = ExportDeliveryFailure(
        primary,
        StateError('cleanup failed'),
      );
      await expectLater(
        materializeExportArtifact(Future<ExportArtifact>.error(wrapped)),
        throwsA(same(primary)),
      );
    },
  );
}
