import 'package:flutter/material.dart';

enum _PresetAppearance { project, text }

/// Stateless square-preset presentation. Lists, labels and selection stay with
/// the consumer; circular drawing swatches retain their separate presentation.
class PresetColorSwatch extends StatelessWidget {
  const PresetColorSwatch.project({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  }) : _appearance = _PresetAppearance.project;

  const PresetColorSwatch.text({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  }) : _appearance = _PresetAppearance.text;

  final int color;
  final bool selected;
  final VoidCallback onTap;
  final _PresetAppearance _appearance;

  @override
  Widget build(BuildContext context) {
    final text = _appearance == _PresetAppearance.text;
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(text ? 8 : 3);
    return InkWell(
      onTap: onTap,
      borderRadius: text ? radius : null,
      child: Container(
        width: text ? 36 : 24,
        height: text ? 36 : 24,
        decoration: BoxDecoration(
          color: Color(color),
          borderRadius: radius,
          border: Border.all(
            color: selected
                ? colors.primary
                : (text ? colors.outline : Colors.grey),
            width: selected ? 3 : 1,
          ),
        ),
        child: text && selected
            ? Icon(
                Icons.check,
                size: 18,
                color: Color(color).computeLuminance() > .5
                    ? Colors.black
                    : Colors.white,
              )
            : null,
      ),
    );
  }
}
