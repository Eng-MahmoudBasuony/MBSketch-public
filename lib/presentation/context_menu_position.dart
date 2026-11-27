import 'package:flutter/material.dart';

/// Popup positions are distances from overlay edges, not four coordinates.
RelativeRect contextMenuPosition(BuildContext context, Offset globalPoint) {
  final overlay =
      Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
  final point = overlay.globalToLocal(globalPoint);
  return RelativeRect.fromRect(point & Size.zero, Offset.zero & overlay.size);
}
