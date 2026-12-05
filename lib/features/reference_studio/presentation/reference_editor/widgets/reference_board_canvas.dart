import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../design_system/presentation/images/app_image.dart';
import '../../../application/processing/reference_cutout.dart';
import '../../../domain/reference_document.dart';
import 'reference_encoded_image.dart';
import 'reference_svg_preview.dart';

/// Image preparation belongs to source lifecycle; gestures use normalized UI
/// coordinates while the parent owns the current region-selection draft.
class ReferenceBoardCanvas extends StatefulWidget {
  const ReferenceBoardCanvas({
    super.key,
    required this.board,
    required this.selecting,
    required this.advanced,
    required this.start,
    required this.end,
    required this.onSelectionStart,
    required this.onSelectionUpdate,
    required this.onSelectionEnd,
  });
  final ReferenceBoard board;
  final bool selecting, advanced;
  final Offset? start, end;
  final ValueChanged<Offset> onSelectionStart, onSelectionUpdate;
  final VoidCallback onSelectionEnd;
  @override
  State<ReferenceBoardCanvas> createState() => _ReferenceBoardCanvasState();
}

class _ReferenceBoardCanvasState extends State<ReferenceBoardCanvas> {
  String? source;
  Uint8List? bytes;
  double aspect = 1;
  @override
  void initState() {
    super.initState();
    _prepareSource();
  }

  @override
  void didUpdateWidget(covariant ReferenceBoardCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    _prepareSource();
  }

  void _prepareSource() {
    final next = widget.board.candidate ?? widget.board.image;
    if (next == source) return;
    source = next;
    bytes = next == null ? null : base64Decode(next);
    if (bytes case final value?) {
      final header = ByteData.sublistView(value);
      aspect = header.getUint32(16) / header.getUint32(20);
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = bytes;
    if (image == null) return const SizedBox.shrink();
    final board = widget.board;
    final canSelect =
        widget.selecting &&
        board.editableScene == null &&
        board.editableCandidate == null;
    return LayoutBuilder(
      builder: (context, box) {
        Offset normalized(Offset local) => Offset(
          (local.dx / box.maxWidth).clamp(0, 1),
          (local.dy / (box.maxWidth / aspect)).clamp(0, 1),
        );
        return AspectRatio(
          aspectRatio: aspect,
          child: GestureDetector(
            onPanStart: canSelect
                ? (event) =>
                      widget.onSelectionStart(normalized(event.localPosition))
                : null,
            onPanUpdate: canSelect
                ? (event) =>
                      widget.onSelectionUpdate(normalized(event.localPosition))
                : null,
            onPanEnd: canSelect ? (_) => widget.onSelectionEnd() : null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppImage.memory(image, fit: BoxFit.fill, gaplessPlayback: true),
                if (board.candidate == null)
                  for (final part in board.parts.where(
                    (part) => part.image != null || part.svg != null,
                  ))
                    Positioned(
                      left: part.crop.left * box.maxWidth,
                      top: part.crop.top * box.maxWidth / aspect,
                      width: part.crop.width * box.maxWidth,
                      height: part.crop.height * box.maxWidth / aspect,
                      child: part.svg != null
                          ? ReferenceSvgPreview(svg: part.svg!)
                          : ReferenceEncodedImage(
                              data: part.image!,
                              alignment: Alignment.topLeft,
                              fit: BoxFit.contain,
                            ),
                    ),
                if (widget.selecting)
                  CustomPaint(
                    painter: _RegionPainter(widget.start, widget.end),
                  ),
                if (widget.advanced &&
                    !widget.selecting &&
                    board.parts.isNotEmpty)
                  CustomPaint(
                    painter: _RegionPainter(null, null, parts: board.parts),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RegionPainter extends CustomPainter {
  _RegionPainter(this.start, this.end, {this.parts = const []});
  final Offset? start, end;
  final List<ReferencePart> parts;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final p in parts) {
      if (p.contours.isNotEmpty) {
        canvas.save();
        canvas.translate(p.crop.left * size.width, p.crop.top * size.height);
        canvas.drawPath(
          cutoutPath(
            p.contours,
            Size(p.crop.width * size.width, p.crop.height * size.height),
          ),
          paint,
        );
        canvas.restore();
      } else {
        canvas.drawRect(
          Rect.fromLTWH(
            p.crop.left * size.width,
            p.crop.top * size.height,
            p.crop.width * size.width,
            p.crop.height * size.height,
          ),
          paint,
        );
      }
    }
    if (start != null && end != null) {
      canvas.drawRect(
        Rect.fromPoints(
          Offset(start!.dx * size.width, start!.dy * size.height),
          Offset(end!.dx * size.width, end!.dy * size.height),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RegionPainter old) => true;
}
