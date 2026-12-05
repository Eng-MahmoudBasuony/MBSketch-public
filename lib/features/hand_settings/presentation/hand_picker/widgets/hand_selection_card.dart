import 'drawing_hand_preview.dart';
import '../../../../../core/document/domain/drawing_hands.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../hand_gallery.dart';
import '../custom_hand_preview_bytes.dart';
import '../../../../design_system/presentation/images/app_image.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class HandSelectionCard extends StatefulWidget {
  const HandSelectionCard({
    super.key,
    required this.hand,
    this.customHand,
    required this.onTap,
    this.decodePreview = decodeHandPreviewBytes,
  });
  final int hand;
  final String? customHand;
  final VoidCallback onTap;
  final Future<Uint8List?> Function(String) decodePreview;

  @override
  State<HandSelectionCard> createState() => _HandSelectionCardState();
}

class _HandSelectionCardState extends State<HandSelectionCard> {
  Uint8List? customBytes;
  int generation = 0;
  int get hand => widget.hand;
  String? get customHand => widget.customHand;
  VoidCallback get onTap => widget.onTap;

  @override
  void initState() {
    super.initState();
    prepareCustomPreview();
  }

  @override
  void didUpdateWidget(HandSelectionCard previous) {
    super.didUpdateWidget(previous);
    if (previous.customHand != customHand ||
        previous.decodePreview != widget.decodePreview) {
      prepareCustomPreview();
    }
  }

  Future<void> prepareCustomPreview() async {
    final request = ++generation;
    customBytes = null;
    final encoded = customHand;
    if (encoded == null) return;
    Uint8List? bytes;
    try {
      bytes = await widget.decodePreview(encoded);
    } catch (_) {
      // Invalid/unavailable preparation keeps the existing placeholder. Late
      // completions never mutate a disposed or replaced preview owner.
    }
    if (!mounted || request != generation) return;
    setState(() => customBytes = bytes);
  }

  @override
  void dispose() {
    generation++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final index = hand.clamp(0, HandGallery.labels.length - 1);
    Widget preview = Icon(
      index == 4 ? Icons.block_rounded : Icons.add_photo_alternate_outlined,
      color: colors.onSurfaceVariant,
    );
    if (index >= 6) {
      preview = DrawingHandPreview(hand: additionalHands[index - 6]);
    } else if (index < 4) {
      preview = AppImage.asset(
        'assets/hands/${HandGallery.assets[index]}.png',
        fit: BoxFit.contain,
      );
    } else if (index == 5 && customHand != null) {
      preview = customBytes == null
          ? const Icon(Icons.add_photo_alternate_outlined)
          : AppImage.memory(
              customBytes!,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.broken_image_outlined),
            );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            context.l10n.handStyle,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 6),
          Semantics(
            button: true,
            label:
                '${context.l10n.handStyle}: ${context.localizeMessage(HandGallery.labels[index])}',
            child: Material(
              color: colors.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: colors.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          width: 88,
                          height: 58,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: preview,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: AppText.body(
                          context.localizeMessage(HandGallery.labels[index]),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.expand_more_rounded,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
