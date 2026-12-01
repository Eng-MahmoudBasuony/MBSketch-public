import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../application/processing/reference_cutout.dart';

class ReferenceCutoutDialog extends StatefulWidget {
  const ReferenceCutoutDialog({
    super.key,
    required this.source,
    required this.initial,
    required this.name,
  });
  final Uint8List source;
  final List<List<Offset>> initial;
  final String name;
  @override
  State<ReferenceCutoutDialog> createState() => _ReferenceCutoutDialogState();
}

class _ReferenceCutoutDialogState extends State<ReferenceCutoutDialog> {
  late List<List<Offset>> loops = [
    for (final p in widget.initial) [...p],
  ];
  final points = <Offset>[];
  late bool isolated = widget.initial.isNotEmpty;
  (int, int)? dragged;
  @override
  Widget build(BuildContext context) {
    final header = ByteData.sublistView(widget.source);
    final aspect = header.getUint32(16) / header.getUint32(20);
    return AlertDialog(
      title: Text('${context.tr('Isolate element')}: ${widget.name}'),
      content: SizedBox(
        width: 760,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.tr(
                  'Outline only this element. Close each outline, then add separate outlines for disconnected details. Existing pixels are preserved; nearby objects stay outside.',
                ),
              ),
              SwitchListTile(
                title: Text(context.tr('Preview isolated element')),
                value: isolated,
                onChanged: (v) => setState(() => isolated = v),
              ),
              SizedBox(
                height: 420,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: aspect,
                    child: LayoutBuilder(
                      builder: (context, box) => GestureDetector(
                        key: const ValueKey('cutout-canvas'),
                        onPanDown: isolated
                            ? null
                            : (d) {
                                dragged = null;
                                for (var i = 0; i < loops.length; i++) {
                                  for (var j = 0; j < loops[i].length; j++) {
                                    final p = loops[i][j];
                                    if ((Offset(
                                                  p.dx * box.maxWidth,
                                                  p.dy * box.maxHeight,
                                                ) -
                                                d.localPosition)
                                            .distance <
                                        14) {
                                      dragged = (i, j);
                                      return;
                                    }
                                  }
                                }
                              },
                        onPanUpdate: isolated
                            ? null
                            : (d) {
                                final vertex = dragged;
                                if (vertex != null) {
                                  setState(
                                    () => loops[vertex.$1][vertex.$2] = Offset(
                                      (d.localPosition.dx / box.maxWidth).clamp(
                                        0,
                                        1,
                                      ),
                                      (d.localPosition.dy / box.maxHeight)
                                          .clamp(0, 1),
                                    ),
                                  );
                                }
                              },
                        onPanEnd: (_) => dragged = null,
                        onTapUp: isolated
                            ? null
                            : (d) => setState(() {
                                if (points.length < 256) {
                                  points.add(
                                    Offset(
                                      (d.localPosition.dx / box.maxWidth).clamp(
                                        0,
                                        1,
                                      ),
                                      (d.localPosition.dy / box.maxHeight)
                                          .clamp(0, 1),
                                    ),
                                  );
                                }
                              }),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const CustomPaint(painter: CutoutCheckerPainter()),
                            if (isolated && loops.isNotEmpty)
                              ClipPath(
                                clipper: _CutoutClipper(loops),
                                child: Image.memory(
                                  widget.source,
                                  fit: BoxFit.fill,
                                  gaplessPlayback: true,
                                ),
                              )
                            else
                              Image.memory(
                                widget.source,
                                fit: BoxFit.fill,
                                gaplessPlayback: true,
                              ),
                            if (!isolated)
                              CustomPaint(
                                painter: _CutoutEditorPainter(loops, points),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (!isolated)
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: !hasCutoutArea(points) || loops.length >= 64
                          ? null
                          : () => setState(() {
                              loops.add([...points]);
                              points.clear();
                            }),
                      child: Text(context.tr('Close outline')),
                    ),
                    TextButton(
                      onPressed: points.isEmpty && loops.isEmpty
                          ? null
                          : () => setState(() {
                              if (points.isNotEmpty) {
                                points.removeLast();
                              } else {
                                loops.removeLast();
                              }
                            }),
                      child: Text(context.tr('Undo outline')),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        loops.clear();
                        points.clear();
                      }),
                      child: Text(context.tr('Redraw outlines')),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('Cancel')),
        ),
        FilledButton(
          onPressed:
              loops.isEmpty || points.isNotEmpty || !loops.every(hasCutoutArea)
              ? null
              : () => Navigator.pop(context, loops),
          child: Text(context.tr('Apply isolation')),
        ),
      ],
    );
  }
}

class _CutoutClipper extends CustomClipper<Path> {
  _CutoutClipper(this.loops);
  final List<List<Offset>> loops;
  @override
  Path getClip(Size size) => cutoutPath(loops, size);
  @override
  bool shouldReclip(covariant _CutoutClipper old) => true;
}

class CutoutCheckerPainter extends CustomPainter {
  const CutoutCheckerPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xffeeeeee),
    );
    final p = Paint()..color = const Color(0xffcccccc);
    for (var y = 0.0; y < size.height; y += 12) {
      for (var x = 0.0; x < size.width; x += 12) {
        if ((x ~/ 12 + y ~/ 12).isEven) {
          canvas.drawRect(Rect.fromLTWH(x, y, 12, 12), p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _CutoutEditorPainter extends CustomPainter {
  _CutoutEditorPainter(this.loops, this.points);
  final List<List<Offset>> loops;
  final List<Offset> points;
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = Colors.cyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawPath(cutoutPath(loops, size), stroke);
    for (final loop in loops) {
      for (final point in loop) {
        canvas.drawCircle(
          Offset(point.dx * size.width, point.dy * size.height),
          3,
          Paint()..color = Colors.cyan,
        );
      }
    }
    if (points.isEmpty) return;
    final p = Path()
      ..moveTo(points.first.dx * size.width, points.first.dy * size.height);
    for (final point in points.skip(1)) {
      p.lineTo(point.dx * size.width, point.dy * size.height);
    }
    canvas.drawPath(p, stroke..color = Colors.orange);
    for (final point in points) {
      canvas.drawCircle(
        Offset(point.dx * size.width, point.dy * size.height),
        3,
        Paint()..color = Colors.orange,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}
