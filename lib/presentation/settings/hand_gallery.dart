import 'drawing_hand_preview.dart';
import '../../domain/drawing_hands.dart';

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../l10n/app_strings.dart';
import 'settings_widgets.dart';

/// Uses the original hand images without cropping or changing drawing settings.
class HandGallery extends StatelessWidget {
  const HandGallery({super.key, required this.selected, this.customHand});

  final int selected;
  final String? customHand;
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
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SettingsDialog(
      title: const LText('Choose a drawing hand'),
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
                children: displayOrder.map((index) {
                  final enabled = index != 5 || customHand != null;
                  final active = index == selected;
                  Widget preview;
                  if (index >= 6) {
                    preview = DrawingHandPreview(
                      hand: additionalHands[index - 6],
                    );
                  } else if (index < 4) {
                    preview = Image.asset(
                      'assets/hands/${assets[index]}.png',
                      fit: BoxFit.contain,
                    );
                  } else if (index == 5 && customHand != null) {
                    try {
                      preview = Image.memory(
                        base64Decode(customHand!),
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) =>
                            const Icon(Icons.broken_image_outlined),
                      );
                    } on FormatException {
                      preview = const Icon(Icons.broken_image_outlined);
                    }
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
                                      child: Text(
                                        context.tr(labels[index]),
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
                                    child: Text(
                                      context.tr(
                                        'Import a PNG in project settings',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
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
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const LText('Cancel'),
        ),
      ],
    );
  }
}
