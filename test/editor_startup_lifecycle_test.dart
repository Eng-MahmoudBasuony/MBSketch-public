import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/presentation/editor_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class _Preferences extends InMemorySharedPreferencesAsync {
  _Preferences() : super.empty();
  int recoveryReads = 0;
  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) {
    if (key == 'opendoodler.recovery') recoveryReads++;
    return super.getString(key, options);
  }
}

void main() {
  testWidgets(
    'closing during hand startup prevents later project reads and initialization work',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      final preferences = _Preferences();
      SharedPreferencesAsyncPlatform.instance = preferences;
      final hand = await rootBundle.load('assets/hands/Light-Skin.png');
      rootBundle.clear();
      final gate = Completer<ByteData>();
      var requested = false;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (path == 'assets/hands/Light-Skin.png') {
          requested = true;
          return gate.future;
        }
        return messenger.delegate.send('flutter/assets', message);
      });
      try {
        await tester.pumpWidget(const OpenDoodlerApp());
        for (var i = 0; i < 20 && !requested; i++) {
          await tester.pump(const Duration(milliseconds: 10));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
        }
        expect(requested, true);
        await tester.pumpWidget(const SizedBox());
        gate.complete(hand);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        expect(preferences.recoveryReads, 0);
        expect(tester.takeException(), isNull);
      } finally {
        if (!gate.isCompleted) gate.complete(hand);
        await tester.pumpWidget(const SizedBox());
        messenger.setMockMessageHandler('flutter/assets', null);
        SharedPreferencesAsyncPlatform.instance = previous;
        rootBundle.clear();
      }
    },
  );
}
