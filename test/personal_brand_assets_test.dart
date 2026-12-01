import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/assets/personal_brand_assets.dart';

void main() {
  test(
    'original personal artwork remains byte-identical after app rebranding',
    () {
      const approved = {
        PersonalBrandAssets.signature:
            '00598831780617129ef5802630fc7949556c78e180df9fb00d31566fa7680223',
        PersonalBrandAssets.snapshot:
            '3984d01cfbb42a6f12cbf9ff59dced35f180825b71825949d81c357c52aa4ba2',
        PersonalBrandAssets.parchment:
            '55c4d3e82b7dba772770e7769ddb5578db72d8ee03ea82f94a3279067b8f3ea4',
      };
      for (final entry in approved.entries) {
        expect(
          sha256.convert(File(entry.key).readAsBytesSync()).toString(),
          entry.value,
        );
      }
    },
  );

  test('application icon generation cannot overwrite personal artwork', () {
    final generator = File('tool/generate_brand_assets.py').readAsStringSync();
    for (final path in [
      PersonalBrandAssets.signature,
      PersonalBrandAssets.snapshot,
      PersonalBrandAssets.parchment,
    ]) {
      expect(generator, isNot(contains(path.split('/').last)));
    }
  });
}
