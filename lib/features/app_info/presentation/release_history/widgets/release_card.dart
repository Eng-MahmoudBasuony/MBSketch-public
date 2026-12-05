import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/release_entry.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../release_notes_localization.dart';

enum _ReleaseCardKind { installed, archive }

class ReleaseCard extends StatelessWidget {
  const ReleaseCard.current({super.key, required this.entry})
    : _kind = _ReleaseCardKind.installed;
  const ReleaseCard.archived({super.key, required this.entry})
    : _kind = _ReleaseCardKind.archive;

  final ReleaseEntry entry;
  final _ReleaseCardKind _kind;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final appearance = switch (_kind) {
      _ReleaseCardKind.installed => (
        border: colors.primary,
        icon: Icons.auto_awesome_outlined,
        subtitle: context.l10n.installedRelease,
        expanded: true,
      ),
      _ReleaseCardKind.archive => (
        border: colors.outlineVariant,
        icon: Icons.history,
        subtitle: context.l10n.viewChanges,
        expanded: false,
      ),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: appearance.border),
      ),
      child: ExpansionTile(
        key: PageStorageKey(entry.version),
        initiallyExpanded: appearance.expanded,
        leading: Icon(appearance.icon, color: colors.primary),
        title: AppText(
          '${context.l10n.version} ${entry.version}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: AppText(appearance.subtitle),
        childrenPadding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
        children: [
          for (final change in entry.changesForLocale(
            Localizations.localeOf(context),
          ))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 10, top: 3),
                    child: Icon(
                      Icons.check_circle_outline,
                      size: 17,
                      color: colors.primary,
                    ),
                  ),
                  Expanded(
                    child: AppText(change, style: const TextStyle(height: 1.5)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
