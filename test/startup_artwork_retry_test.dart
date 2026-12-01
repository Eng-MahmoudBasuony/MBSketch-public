import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'startup retry preserves successful artwork and Future identity',
    () async {
      final store = ArtworkStore();
      final graphic = Graphic(
        svg: '<svg width="10" height="10"><path d="M0 0L10 10" stroke="red"/></svg>',
      );
      try {
        final pending = store.load(graphic);
        final artwork = await pending;
        await store.discardFailedLoadsFor([graphic]);
        expect(store.load(graphic), same(pending));
        expect(await store.load(graphic), same(artwork));
      } finally {
        await store.dispose();
      }
    },
  );

  test(
    'startup retry clears only failed entries in requested graphics scope',
    () async {
      rootBundle.clear();
      final store = ArtworkStore();
      final messenger = binding.defaultBinaryMessenger;
      var fail = true, fontReads = 0;
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (path == 'assets/fonts/NotoSans-Regular.ttf') {
          fontReads++;
          if (fail) return Future.value(null);
        }
        return messenger.delegate.send('flutter/assets', message);
      });
      try {
        final selected = Graphic(text: 'retry selected');
        final unrelated = Graphic(text: 'retain unrelated failure');
        final selectedFuture = store.load(selected),
            unrelatedFuture = store.load(unrelated);
        await Future.wait([
          expectLater(selectedFuture, throwsA(isA<FlutterError>())),
          expectLater(unrelatedFuture, throwsA(isA<FlutterError>())),
        ]);
        expect(fontReads, 2);
        await store.discardFailedLoadsFor([selected]);
        expect(store.load(unrelated), same(unrelatedFuture));
        await expectLater(store.load(unrelated), throwsA(isA<FlutterError>()));
        fail = false;
        final retried = store.load(selected);
        expect(identical(retried, selectedFuture), false);
        final artwork = await retried;
        expect(fontReads, 3);
        await store.discardFailedLoadsFor([selected, unrelated]);
        expect(store.load(selected), same(retried));
        expect(await store.load(selected), same(artwork));
      } finally {
        await store.dispose();
        messenger.setMockMessageHandler('flutter/assets', null);
        rootBundle.clear();
      }
    },
  );

  test(
    'closing during failed startup cleanup never resurrects a load',
    () async {
      rootBundle.clear();
      final store = ArtworkStore();
      final messenger = binding.defaultBinaryMessenger;
      final gate = Completer<ByteData?>();
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (path == 'assets/fonts/NotoSans-Regular.ttf') return gate.future;
        return messenger.delegate.send('flutter/assets', message);
      });
      try {
        final graphic = Graphic(text: 'pending startup close');
        final pending = store.load(graphic);
        final rejected = expectLater(pending, throwsA(isA<FlutterError>()));
        final cleanup = store.discardFailedLoadsFor([graphic]);
        final disposal = store.dispose();
        gate.complete(null);
        await rejected;
        await cleanup;
        await disposal;
        await store.discardFailedLoadsFor([graphic]);
        await expectLater(store.load(graphic), throwsStateError);
      } finally {
        if (!gate.isCompleted) gate.complete(null);
        await store.dispose();
        messenger.setMockMessageHandler('flutter/assets', null);
        rootBundle.clear();
      }
    },
  );
}
