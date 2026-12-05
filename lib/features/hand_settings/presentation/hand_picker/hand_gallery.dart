import 'widgets/drawing_hand_preview.dart';
import '../../../../core/document/domain/drawing_hands.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/settings/settings_widgets.dart';
import 'custom_hand_preview_bytes.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';

/// Uses the original hand images without cropping or changing drawing settings.
class HandGallery extends StatefulWidget {
  const HandGallery({
    super.key,
    required this.selected,
    this.customHand,
    this.decodePreview = decodeHandPreviewBytes,
  });

  final int selected;
  final String? customHand;
  final Future<Uint8List?> Function(String) decodePreview;
  static const labels = [
    'Light Skin',
    'Dark Skin',
    'Cartoon',
    'Scrap Book',
    'None',
    'Custom',
    'Fine pen',
    'Front marker',
    'Writing marker',
    'Blue marker',
    'Dark skin marker',
    'Technical pen',
    'Wheat skin ink pen',
    'Wheat skin black pencil',
    'Wheat skin black fineliner',
  ];
  // Video presentation preference; these values are stable saved hand IDs.
  static const displayOrder = [
    14,
    13,
    0,
    12,
    1,
    8,
    6,
    11,
    9,
    10,
    7,
    2,
    3,
    4,
    5,
  ];
  static const assets = ['Light-Skin', 'Dark-Skin', 'Cartoon', 'ScrapBook'];

  @override
  State<HandGallery> createState() => _HandGalleryState();
}

class _HandGalleryState extends State<HandGallery> {
  Future<Uint8List?>? customPreview;
  @override
  void initState() {
    super.initState();
    prepareCustomPreview();
  }

  @override
  void didUpdateWidget(HandGallery previous) {
    super.didUpdateWidget(previous);
    if (previous.customHand != widget.customHand ||
        previous.decodePreview != widget.decodePreview) {
      prepareCustomPreview();
    }
  }

  void prepareCustomPreview() {
    final encoded = widget.customHand;
    customPreview = encoded == null
        ? null
        : Future<Uint8List?>.sync(() => widget.decodePreview(encoded));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SettingsDialog(
      title: AppText(context.l10n.chooseDrawingHand),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 440 ? 3 : 2;
              final width =
                  (constraints.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                // Presentation order is independent of persisted hand IDs.
                children: HandGallery.displayOrder.map((index) {
                  final enabled = index != 5 || widget.customHand != null;
                  final active = index == widget.selected;
                  Widget preview;
                  if (index >= 6) {
                    preview = DrawingHandPreview(
                      hand: additionalHands[index - 6],
                    );
                  } else if (index < 4) {
                    preview = AppImage.asset(
                      'assets/hands/${HandGallery.assets[index]}.png',
                      fit: BoxFit.contain,
                    );
                  } else if (index == 5 && widget.customHand != null) {
                    // FutureBuilder owns completion subscriptions and rejects
                    // stale/disposed futures. Do not display retained old data
                    // while a replacement source is still being prepared.
                    preview = FutureBuilder<Uint8List?>(
                      future: customPreview,
                      builder: (_, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Icon(Icons.add_photo_alternate_outlined);
                        }
                        final bytes = snapshot.data;
                        return bytes == null
                            ? const Icon(Icons.broken_image_outlined)
                            : AppImage.memory(
                                bytes,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) =>
                                    const Icon(Icons.broken_image_outlined),
                              );
                      },
                    );
                  } else {
                    preview = Icon(
                      index == 4
                          ? Icons.block_rounded
                          : Icons.add_photo_alternate_outlined,
                      size: 36,
                      color: colors.onSurfaceVariant,
                    );
                  }
                  return SizedBox(
                    width: width,
                    child: Semantics(
                      button: true,
                      enabled: enabled,
                      selected: active,
                      child: Material(
                        color: active
                            ? colors.primaryContainer
                            : colors.surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: active
                                ? colors.primary
                                : colors.outlineVariant,
                            width: active ? 2 : 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: enabled
                              ? () => Navigator.of(context).pop(index)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                SizedBox(
                                  height: 108,
                                  width: double.infinity,
                                  child: preview,
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: AppText(
                                        context.localizeMessage(
                                          HandGallery.labels[index],
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                    if (active)
                                      Icon(
                                        Icons.check_circle_rounded,
                                        size: 18,
                                        color: colors.primary,
                                      ),
                                  ],
                                ),
                                if (!enabled)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: AppText.caption(
                                      context.l10n.importPngProjectSettings,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ),
      ),
      actions: [
        AppButton.text(
          onPressed: () => Navigator.of(context).pop(),
          child: AppText(context.l10n.cancel),
        ),
      ],
    );
  }
}
