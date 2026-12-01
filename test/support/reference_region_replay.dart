import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_region_policy.dart';

/// QA only. Proposals belong to the exact normalized pixels sent to region
/// inference, not the differently compressed raw PNG returned by generation.
Future<({List<Map<String, dynamic>> regions, Map<String, Object?> provenance})>
readReviewedRegionReplay(
  Directory saved, {
  required String model,
  required Uint8List image,
  required String referenceSHA256,
}) async {
  final generation = jsonDecode(
    await File('${saved.path}/image-1-request.json').readAsString(),
  ) as Map;
  if (generation['referenceSHA256'] != referenceSHA256) {
    throw const FormatException('Region replay reference mismatch');
  }
  File? regionRequest;
  Map? request;
  await for (final file in saved.list()) {
    if (file is! File ||
        !file.path.endsWith('-request.json') ||
        !file.uri.pathSegments.last.startsWith('ai-')) {
      continue;
    }
    final value = jsonDecode(await file.readAsString()) as Map;
    if ((value['schema'] as Map?)?['properties'] is Map &&
        ((value['schema']['properties'] as Map).containsKey('parts'))) {
      if (regionRequest != null) {
        throw const FormatException('Ambiguous recorded region request');
      }
      regionRequest = file;
      request = value;
    }
  }
  if (regionRequest == null ||
      request!['model'] != model ||
      request['instructions'] !=
          referenceRegionInstructions(
            ReferenceRegionPurpose.completeTeachingUnits,
          )) {
    throw const FormatException('Region replay model or policy mismatch');
  }
  final recorded = await File(
    regionRequest.path.replaceFirst('-request.json', '-image.png'),
  ).readAsBytes();
  final normalizedSHA = sha256.convert(image).toString();
  if (sha256.convert(recorded).toString() != normalizedSHA) {
    throw const FormatException('Region replay normalized source mismatch');
  }
  final regions = (jsonDecode(
    await File('${saved.path}/regions-1.json').readAsString(),
  ) as List).map((p) => Map<String, dynamic>.from(p as Map)).toList();
  return (
    regions: regions,
    provenance: {
      'sourceRawSHA256': sha256
          .convert(await File('${saved.path}/image-1.png').readAsBytes())
          .toString(),
      'normalizedRegionInputSHA256': normalizedSHA,
      'referenceSHA256': referenceSHA256,
      'regionsSHA256': sha256
          .convert(utf8.encode(jsonEncode(regions)))
          .toString(),
      'recordedRegionRequest': regionRequest.path,
      'scope': 'Diagnostic reuse of exact previously accepted proposals against their actual normalized inference input; no coordinate edits or region inference.',
    },
  );
}
