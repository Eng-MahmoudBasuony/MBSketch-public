part of 'reference_document.dart';

extension _BoardScene on ReferenceBoard {
  Scene _toScene(Size canvas, String reference) {
    if (!approved || image == null) throw StateError('Approve board first');
    final editable = editableScene;
    if (editable != null) {
      if (!supportsTechnicalCanvas(canvas)) {
        throw const FormatException(technicalCanvasMessage);
      }
      final metadata = editable.sourceJson[technicalBoardKey] as Map;
      final original = metadata['canvas'] as List;
      final width = (original[0] as num).toDouble(),
          height = (original[1] as num).toDouble();
      final scale = math.min(canvas.width / width, canvas.height / height);
      final origin = Offset(
        (canvas.width - width * scale) / 2,
        (canvas.height - height * scale) / 2,
      );
      return editable.copyWith(
        sourceJson: {
          ...editable.sourceJson,
          'FlutterVisualReference': reference,
          referenceBoardKey: id,
          technicalBoardKey: {
            ...metadata,
            'canvas': [canvas.width, canvas.height],
          },
        },
        graphics: scale == 1 && origin == Offset.zero
            ? editable.graphics
            : [
                for (final graphic in editable.graphics)
                  graphic.copyWith(
                    x: origin.dx + graphic.x * scale,
                    y: origin.dy + graphic.y * scale,
                    width: graphic.width * scale,
                    height: graphic.height * scale,
                  ),
              ],
      );
    }
    final header = ByteData.sublistView(rasterBytes({'png': image!}));
    final ratio = header.getUint32(16) / header.getUint32(20);
    final width = math.min(canvas.width, canvas.height * ratio);
    final height = width / ratio;
    final origin = Offset(
      (canvas.width - width) / 2,
      (canvas.height - height) / 2,
    );
    final sources = parts.isEmpty
        ? [
            ReferencePart(
              id: 'whole',
              svg: wholeSvg,
              name: title,
              crop: const Rect.fromLTWH(0, 0, 1, 1),
            ),
          ]
        : parts;
    final revision = sha256
        .convert(
          utf8.encode(
            jsonEncode({
              'image': image,
              if (parts.isEmpty && wholeSvg != null) 'wholeSvg': wholeSvg,
              'parts': [
                for (final p in parts)
                  {
                    'id': p.id,
                    'name': p.name,
                    'crop': [
                      p.crop.left,
                      p.crop.top,
                      p.crop.width,
                      p.crop.height,
                    ],
                    'image': p.image,
                    'svg': p.svg,
                  },
              ],
            }),
          ),
        )
        .toString()
        .substring(0, 16);
    return Scene(
      id: '$id-$revision',
      name: title,
      holdDuration: 2,
      sourceJson: {'FlutterVisualReference': reference},
      graphics: [
        for (final p in sources)
          Graphic(
            id: '$id-${p.id}',
            name: p.name,
            svg: p.svg,
            x: origin.dx + p.crop.left * width,
            y: origin.dy + p.crop.top * height,
            width: p.crop.width * width,
            height: p.crop.height * height,
            duration: 2,
            sourceJson: {
              if (p.originalCrop != null)
                'FlutterReferenceCropRepair': {
                  'original': [
                    p.originalCrop!.left,
                    p.originalCrop!.top,
                    p.originalCrop!.width,
                    p.originalCrop!.height,
                  ],
                  'repaired': [
                    p.crop.left,
                    p.crop.top,
                    p.crop.width,
                    p.crop.height,
                  ],
                },
              if (p.svg != null)
                'FlutterReferenceSource': {
                  'png': p.image ?? image,
                  'crop': p.image != null
                      ? [0, 0, 1, 1]
                      : [p.crop.left, p.crop.top, p.crop.width, p.crop.height],
                },
              if (p.svg == null)
                rasterArtworkKey: {
                  'png': p.image ?? image,
                  'crop': p.image != null
                      ? [0, 0, 1, 1]
                      : [p.crop.left, p.crop.top, p.crop.width, p.crop.height],
                },
            },
          ),
      ],
    );
  }
}
