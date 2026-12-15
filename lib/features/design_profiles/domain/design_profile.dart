import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:crypto/crypto.dart';

import '../../../core/generation/domain/studio_design.dart';
import 'profile_visual_contract.dart';

const defaultDesignProfileId = 'illustrated-teaching-default-v1';
const defaultDesignProfileName = 'Default';

/// Bounds apply to normalized, portable PNGs, not the original imported files.
/// Six references keep each generation request bounded; the byte budget also
/// bounds project snapshots and the catalog regardless of image compression.
const designReferenceLimit = 6;
const designReferenceEdge = 1024;
const designReferenceByteLimit = 4 * 1024 * 1024;
const designReferenceSetByteLimit = 8 * 1024 * 1024;
const designProfileLimit = 12;
const designCatalogByteLimit = 24 * 1024 * 1024;
const designProfileNameLimit = 80;
const designReferenceNoteLimit = 600;
const designDirectionLimit = 2000;

String _text(dynamic value, int limit, {bool empty = false}) {
  if (value is! String ||
      value.length > limit ||
      (!empty && value.trim().isEmpty)) {
    throw const FormatException('Invalid design profile text');
  }
  return value.trim();
}

class DesignReference {
  DesignReference({
    required String name,
    String note = '',
    required Uint8List png,
  }) : name = _text(name, designProfileNameLimit),
       note = _text(note, designReferenceNoteLimit, empty: true),
       png = Uint8List.fromList(png).asUnmodifiableView(),
       digest = sha256.convert(png).toString() {
    // Decode/normalization belongs to the import boundary. Check the portable
    // format and dimensions here too before trusting persisted metadata.
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    if (png.length < 33 ||
        png.length > designReferenceByteLimit ||
        !List.generate(8, (i) => png[i] == signature[i]).every((v) => v)) {
      throw const FormatException('Invalid design reference');
    }
    final data = ByteData.sublistView(png);
    var offset = 8, chunks = 0;
    var hasPixels = false, ended = false;
    while (offset + 12 <= png.length) {
      final length = data.getUint32(offset);
      final end = offset + 12 + length;
      if (end > png.length ||
          (chunks == 0 && length != 13) ||
          getCrc32(Uint8List.sublistView(png, offset + 4, end - 4)) !=
              data.getUint32(end - 4)) {
        throw const FormatException('Invalid design reference');
      }
      final type = ascii.decode(
        png.sublist(offset + 4, offset + 8),
        allowInvalid: true,
      );
      if (type == 'IDAT' && length > 0) hasPixels = true;
      chunks++;
      offset = end;
      if (type == 'IEND') {
        ended = length == 0 && end == png.length;
        break;
      }
    }
    if (!hasPixels || !ended) {
      throw const FormatException('Invalid design reference');
    }
    final width = data.getUint32(16), height = data.getUint32(20);
    if (width < 1 ||
        height < 1 ||
        width > designReferenceEdge ||
        height > designReferenceEdge ||
        ascii.decode(png.sublist(12, 16), allowInvalid: true) != 'IHDR') {
      throw const FormatException('Invalid design reference');
    }
  }
  final String name, note;
  final Uint8List png;
  final String digest;
  DesignReference._metadata(DesignReference source, String note)
    : name = source.name,
      note = _text(note, designReferenceNoteLimit, empty: true),
      png = source.png,
      digest = source.digest;
  DesignReference withNote(String note) =>
      DesignReference._metadata(this, note);
  Map<String, dynamic> toJson() => {
    'name': name,
    'note': note,
    'sha256': digest,
    'png': base64Encode(png),
  };
  factory DesignReference.fromJson(dynamic value) {
    if (value is! Map ||
        value['png'] is! String ||
        (value['png'] as String).length >
            ((designReferenceByteLimit + 2) ~/ 3) * 4) {
      throw const FormatException('Invalid design reference');
    }
    final reference = DesignReference(
      name: _text(value['name'], designProfileNameLimit),
      note: _text(value['note'] ?? '', designReferenceNoteLimit, empty: true),
      png: base64Decode(value['png'] as String),
    );
    if (value['sha256'] != reference.digest) {
      throw const FormatException('Design reference checksum mismatch');
    }
    return reference;
  }
}

/// A self-contained snapshot. No file paths or live links to the catalog.
class DesignProfile {
  factory DesignProfile({
    required String id,
    required String name,
    StudioDesign design = const StudioDesign(),
    String direction = '',
    Iterable<DesignReference> references = const [],
  }) => DesignProfile._(
    id: id,
    name: name,
    design: StudioDesign.fromJson(design.toJson()),
    direction: direction,
    references: references,
  );
  DesignProfile._({
    required String id,
    required String name,
    required this.design,
    required String direction,
    required Iterable<DesignReference> references,
  }) : id = _text(id, 100),
       name = _text(name, designProfileNameLimit),
       direction = _text(direction, designDirectionLimit, empty: true),
       references = List.unmodifiable(references) {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(this.id) ||
        this.references.length > designReferenceLimit ||
        referenceBytes > designReferenceSetByteLimit ||
        this.references.map((r) => r.digest).toSet().length !=
            this.references.length) {
      throw const FormatException('Invalid design profile');
    }
  }
  final String id, name, direction;

  /// Renaming the bundled profile makes its name user content.
  bool get hasDefaultLabel =>
      id == defaultDesignProfileId && name == defaultDesignProfileName;

  final StudioDesign design;
  final List<DesignReference> references;
  int get referenceBytes => references.fold(0, (n, r) => n + r.png.length);

  /// Excludes catalog ID/name and typography: renaming a profile does not
  /// invalidate artwork, while order, reference notes and direction do.
  late final String artworkKey = references.isEmpty && direction.isEmpty
      ? design.style
      : '${design.style}:${sha256.convert(utf8.encode(jsonEncode({
          'direction': direction,
          'visualPolicy': profileVisualPolicyRevision,
          'references': [
            for (final r in references) {'sha256': r.digest, 'note': r.note},
          ],
        })))}';
  DesignProfile copyWith({
    String? name,
    StudioDesign? design,
    String? direction,
    Iterable<DesignReference>? references,
  }) => DesignProfile._(
    id: id,
    name: name ?? this.name,
    design: design == null
        ? this.design
        : StudioDesign.fromJson(design.toJson()),
    direction: direction ?? this.direction,
    references: references ?? this.references,
  );
  Map<String, dynamic> toJson() => {
    'version': 1,
    'id': id,
    'name': name,
    'design': design.toJson(),
    'direction': direction,
    'references': references.map((r) => r.toJson()).toList(),
  };
  factory DesignProfile.fromJson(dynamic value) {
    if (value is! Map ||
        value['version'] != 1 ||
        value['references'] is! List ||
        (value['references'] as List).length > designReferenceLimit) {
      throw const FormatException('Invalid design profile');
    }
    return DesignProfile(
      id: _text(value['id'], 100),
      name: _text(value['name'], designProfileNameLimit),
      design: StudioDesign.fromJson(value['design']),
      direction: _text(
        value['direction'] ?? '',
        designDirectionLimit,
        empty: true,
      ),
      references: (value['references'] as List).map(DesignReference.fromJson),
    );
  }
}

List<DesignProfile> validateDesignCatalog(Iterable<DesignProfile> profiles) {
  final result = List<DesignProfile>.unmodifiable(profiles);
  if (result.length > designProfileLimit ||
      result.map((p) => p.id).toSet().length != result.length ||
      result.map((p) => p.name.toLowerCase()).toSet().length != result.length ||
      result.fold<int>(
            0,
            (n, p) => n + utf8.encode(jsonEncode(p.toJson())).length,
          ) >
          designCatalogByteLimit) {
    throw const FormatException('Invalid design profile catalog');
  }
  return result;
}

String profileSnapshotDigest(DesignProfile profile) =>
    sha256.convert(utf8.encode(jsonEncode(profile.toJson()))).toString();
