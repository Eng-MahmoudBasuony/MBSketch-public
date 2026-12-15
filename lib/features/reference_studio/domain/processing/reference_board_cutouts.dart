import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;

import '../reference_crop_bounds.dart';
import '../reference_document.dart';
import 'reference_background.dart';
import 'reference_cutout.dart';
import 'reference_surfaces.dart';

Future<Image> _decodeImage(String png) async {
  final codec = await instantiateImageCodec(base64Decode(png));
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

Future<Uint8List> cropReferenceImage(String png, Rect r) async {
  final image = await _decodeImage(png);
  try {
    final source = Rect.fromLTWH(
      r.left * image.width,
      r.top * image.height,
      r.width * image.width,
      r.height * image.height,
    );
    final recorder = PictureRecorder();
    Canvas(recorder)
        .drawImageRect(image, source, Offset.zero & source.size, Paint());
    final picture = recorder.endRecording();
    try {
      final cut = await picture.toImage(
        source.width.ceil(),
        source.height.ceil(),
      );
      try {
        return (await cut.toByteData(format: ImageByteFormat.png))!.buffer
            .asUint8List();
      } finally {
        cut.dispose();
      }
    } finally {
      picture.dispose();
    }
  } finally {
    image.dispose();
  }
}

class ReferenceBoardCutouts {
  const ReferenceBoardCutouts({
    required this.persist,
    required this.isObsolete,
    required this.cropImage,
  });
  final Future<void> Function(ReferenceBoard) persist;
  final bool Function() isObsolete;
  final Future<Uint8List> Function(String, Rect) cropImage;
  String _cutoutSignature(ReferenceBoard board) {
    return sha256
        .convert(
          utf8.encode(
            jsonEncode([
              'contained-foreground-v7',
              board.image,
              for (final p in board.parts)
                [
                  p.id,
                  p.crop.left,
                  p.crop.top,
                  p.crop.width,
                  p.crop.height,
                  cutoutJson(p.contours),
                  p.automaticContours,
                  p.cutoutSource ?? p.image,
                ],
            ]),
          ),
        )
        .toString();
  }

  Future<ReferenceBoard> _completeCrops(ReferenceBoard board) async {
    final originalImage = await _decodeImage(board.image!);
    try {
      final raw = (await originalImage.toByteData(
        format: ImageByteFormat.rawStraightRgba,
      ))!.buffer.asUint8List();
      final crops = await compute(completeReferenceCrops, {
        'pixels': raw,
        'width': originalImage.width,
        'height': originalImage.height,
        'crops': [for (final p in board.parts) p.originalCrop ?? p.crop],
        'enabled': [for (final p in board.parts) p.automaticContours],
      });
      final parts = <ReferencePart>[];
      for (final entry in board.parts.indexed) {
        final part = entry.$2, crop = crops[entry.$1];
        if (crop == part.crop) {
          parts.add(part);
          continue;
        }
        final source = base64Encode(await cropImage(board.image!, crop));
        parts.add(
          ReferencePart(
            id: part.id,
            name: part.name,
            crop: crop,
            originalCrop: part.originalCrop ?? part.crop,
            image: source,
            cutoutSource: source,
            candidate: part.candidate,
            automaticContours: true,
            contours: [
              for (final loop in part.contours)
                [
                  for (final p in loop)
                    Offset(
                      (part.crop.left + p.dx * part.crop.width - crop.left) /
                          crop.width,
                      (part.crop.top + p.dy * part.crop.height - crop.top) /
                          crop.height,
                    ),
                ],
            ],
          ),
        );
      }
      return board.copyWith(parts: parts);
    } finally {
      originalImage.dispose();
    }
  }

  Future<ReferenceBoard> check(ReferenceBoard board) async {
    final signature = _cutoutSignature(board);
    if (signature == board.cutoutSignature) return board;
    if (board.parts.any((p) => p.automaticContours)) {
      board = await _completeCrops(board);
    }
    final outlined = board.parts
        .where((p) => p.contours.isNotEmpty || p.automaticContours)
        .toList();
    final masks = [
      for (final part in outlined)
        [
          for (final loop in part.contours)
            [
              for (final p in loop)
                Offset(
                  part.crop.left + p.dx * part.crop.width,
                  part.crop.top + p.dy * part.crop.height,
                ),
            ],
        ],
    ];
    if (masks.isEmpty ||
        (masks.length < 2 && !outlined.any((p) => p.automaticContours))) {
      return board;
    }
    final image = await _decodeImage(board.image!);
    try {
      final raw = (await image.toByteData(
        format: ImageByteFormat.rawStraightRgba,
      ))!;
      final pixels = await compute(clearExteriorPaper, {
        'pixels': raw.buffer.asUint8List(),
        'width': image.width,
        'height': image.height,
      });
      final input = <String, Object>{
        'pixels': pixels,
        'width': image.width,
        'height': image.height,
        'masks': masks,
        'crops': [for (final p in outlined) p.crop],
        'ids': [for (final p in outlined) p.id],
        'automatic': [for (final p in outlined) p.automaticContours],
      };
      final overlap = await compute(firstCutoutOverlap, input);
      if (overlap == null &&
          board.cutoutSignature == null &&
          !outlined.any((p) => p.automaticContours)) {
        return board;
      }
      final owners = await compute(completeAutomaticCutoutOwnership, input);
      final surfaces = await compute(referenceSurfaces, {
        ...input,
        'owners': owners,
      });
      final parts = [...board.parts];
      var changed = false;
      for (var label = 0; label < outlined.length; label++) {
        final part = outlined[label];
        final original = part.cutoutSource ?? part.image;
        final source = original == null
            ? await cropImage(board.image!, part.crop)
            : base64Decode(original);
        final clipped = part.automaticContours
            ? source
            : await isolateReferencePixels(source, part.contours);
        final isolated = base64Encode(
          await applyCutoutOwnership(
            clipped,
            part.crop,
            surfaces['resolvedOwners'] as Int16List? ?? owners,
            label,
            image.width,
            image.height,
            unmasked: source,
            surfaces: surfaces,
          ),
        );
        if (isObsolete()) return board;
        if (isolated == part.image) continue;
        changed = true;
        parts[parts.indexWhere((p) => p.id == part.id)] = ReferencePart(
          id: part.id,
          name: part.name,
          crop: part.crop,
          originalCrop: part.originalCrop,
          image: isolated,
          candidate: part.candidate,
          cutoutSource: part.cutoutSource ?? base64Encode(source),
          contours: part.contours,
          automaticContours: part.automaticContours,
        );
      }
      final resolved = board.copyWith(
        parts: changed ? parts : null,
        cutoutSignature: _cutoutSignature(
          board.copyWith(parts: changed ? parts : null),
        ),
      );
      await persist(resolved);
      return resolved;
    } finally {
      image.dispose();
    }
  }
}
