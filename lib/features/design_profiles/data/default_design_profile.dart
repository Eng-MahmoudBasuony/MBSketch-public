import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/design_profile.dart';
import '../../../core/generation/domain/studio_design.dart';

const defaultDesignProfileId = 'illustrated-teaching-default-v1';
const defaultDesignProfileName = 'Default';
const _assetRoot = 'assets/design_profiles/default';

/// Bundled, selectable preset. It is independent of the user's writable
/// catalog: loading it never seeds, replaces or repairs saved user data.
Future<DesignProfile> loadDefaultDesignProfile({AssetBundle? bundle}) async {
  final assets = bundle ?? rootBundle;
  final metadata = jsonDecode(
    await assets.loadString('$_assetRoot/profile.json'),
  );
  if (metadata is! Map ||
      metadata['version'] != 1 ||
      metadata['references'] is! List) {
    throw const FormatException('Invalid default design profile');
  }
  final references = <DesignReference>[];
  for (final item in metadata['references'] as List) {
    if (item is! Map ||
        item['asset'] is! String ||
        !RegExp(r'^style-[1-6]\.png$').hasMatch(item['asset'] as String)) {
      throw const FormatException('Invalid default design reference');
    }
    final bytes = await assets.load('$_assetRoot/${item['asset']}');
    final reference = DesignReference(
      name: item['name'] as String,
      note: item['note'] as String,
      png: bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    if (reference.digest != item['sha256']) {
      throw const FormatException('Default design reference checksum mismatch');
    }
    references.add(reference);
  }
  if (references.isEmpty || references.length > designReferenceLimit) {
    throw const FormatException('Invalid default design reference set');
  }
  return DesignProfile(
    id: defaultDesignProfileId,
    name: defaultDesignProfileName,
    design: StudioDesign.fromJson(metadata['design']),
    direction: metadata['direction'] as String,
    references: references,
  );
}
