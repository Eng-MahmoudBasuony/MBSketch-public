import 'dart:convert';

import '../../design_profiles/domain/profile_visual_contract.dart';

import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const directorVisualProductionKey = 'FlutterDirectorVisualProduction';

/// Computed once on a worker before inference, never during preview/playback.
/// Saved identity rejects replay without depending on temporary board IDs.
String directorVisualProductionIdentity(Map<String, Object?> input) => sha256
    .convert(
      utf8.encode(
        jsonEncode({
          'script': input['script'],
          if (input['designProfile'] != null)
            'designProfile': input['designProfile'],
          if (input['designProfile'] != null)
            'profileVisualPolicy': profileVisualPolicyRevision,
          'direction': input['direction'],
          'recording': input['recording'],
          'reference': sha256
              .convert(input['reference'] as Uint8List)
              .toString(),
        }),
      ),
    )
    .toString();
