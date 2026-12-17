import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../formatted_text_controller.dart';
import '../text_editor_cubit.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';

typedef _FontStyle = ({bool bold, bool italic});

class TextStyleFields extends StatelessWidget {
  const TextStyleFields({
    super.key,
    required this.cubit,
    required this.text,
    required this.size,
  });
  final TextEditorCubit cubit;
  final FormattedTextController text;
  final TextEditingController size;
  @override
  Widget build(BuildContext context) {
    final g = cubit.state.graphic;
    final selected = text.selectedStyle;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: AppMenuField<_FontStyle>(
            initialValue: (
              bold: selected?.bold ?? g.bold,
              italic: selected?.italic ?? g.italic,
            ),
            decoration: InputDecoration(labelText: context.l10n.fontStyle),
            items: [
              for (final entry in [
                ((bold: false, italic: false), context.l10n.regular),
                ((bold: true, italic: false), context.l10n.bold),
                ((bold: false, italic: true), context.l10n.italic),
                ((bold: true, italic: true), context.l10n.boldItalic),
              ])
                DropdownMenuItem(value: entry.$1, child: AppText(entry.$2)),
            ],
            onChanged: (value) {
              if (value == null) return;
              text.apply('bold', value.bold);
              text.apply('italic', value.italic);
              cubit.update(
                cubit.state.graphic.copyWith(
                  bold: text.bold,
                  italic: text.italic,
                  formatRuns: text.runs,
                ),
                matchFonts: true,
              );
            },
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 100,
          child: AppTextField(
            controller: size,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: context.l10n.fontSize,
              errorText: g.fontSize < 1 || g.fontSize > 1000 ? '1–1000' : null,
            ),
            onChanged: (value) => cubit.update(
              cubit.state.graphic.copyWith(
                fontSize: double.tryParse(value) ?? 0,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
