import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design_system/presentation/branding/brand_logo.dart';

@immutable
class ReleaseEntry {
  const ReleaseEntry({
    required this.version,
    required this.english,
    required this.arabic,
    this.build,
  });
  factory ReleaseEntry.fromJson(Map<String, dynamic> json) => ReleaseEntry(
    version: json['version'] as String,
    build: json['build'] as int?,
    english: List<String>.unmodifiable(json['en'] as List),
    arabic: List<String>.unmodifiable(json['ar'] as List),
  );
  final String version;
  final int? build;
  final List<String> english, arabic;
}

/// A single bundled catalog powers both pages, including offline release history.
class AppInfoPage extends StatelessWidget {
  const AppInfoPage({super.key, required this.releases, required this.history});
  final List<ReleaseEntry> releases;
  final bool history;

  static Future<void> open(BuildContext context, {bool history = false}) async {
    final raw = await rootBundle.loadString('assets/releases/history.json');
    final entries = List<ReleaseEntry>.unmodifiable(
      (jsonDecode(raw) as List).map(
        (e) => ReleaseEntry.fromJson(e as Map<String, dynamic>),
      ),
    );
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AppInfoPage(releases: entries, history: history),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String t(String en, String arabic) => ar ? arabic : en;
    final colors = Theme.of(context).colorScheme;
    final current = releases.first;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          history
              ? t('What’s New', 'ما الجديد')
              : t('About MBSketch', 'حول MBSketch'),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: .35),
                  border: Border.all(color: colors.outlineVariant),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const BrandLogo(size: 72, showName: false),
                    const SizedBox(height: 16),
                    const BrandWordmark(fontSize: 34),
                    const SizedBox(height: 8),
                    Text(
                      t(
                        'Bring your ideas to life, one stroke at a time.',
                        'حوّل أفكارك إلى رسوم تنبض بالحياة، ضربة قلم في كل مرة.',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Chip(
                          avatar: const Icon(Icons.verified_outlined, size: 18),
                          label: Text(
                            '${t('Version', 'الإصدار')} ${current.version}',
                          ),
                        ),
                        Chip(
                          label: Text(
                            '${t('Build', 'البناء')} ${current.build}',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (!history) ...[
                Text(
                  t(
                    'A workspace for visual storytelling',
                    'مساحة لرواية أفكارك بالرسم',
                  ),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  t(
                    'Create whiteboard animations with drawings, text, scenes and audio. Preview your story and export it from one workspace.',
                    'أنشئ فيديوهات السبورة باستخدام الرسومات والنصوص والمشاهد والصوت، وعاين قصتك ثم صدّرها من مساحة عمل واحدة.',
                  ),
                ),
                const SizedBox(height: 24),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.history),
                  title: Text(t('What’s New', 'ما الجديد')),
                  subtitle: Text(
                    t(
                      'Explore this release and the complete recorded history.',
                      'تصفّح إضافات هذا الإصدار وكل الإصدارات الموثقة.',
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          AppInfoPage(releases: releases, history: true),
                    ),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.description_outlined),
                  title: Text(
                    t('Open-source licenses', 'تراخيص المصادر المفتوحة'),
                  ),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'MBSketch',
                    applicationVersion: '${current.version}+${current.build}',
                    applicationLegalese: t(
                      'MBSketch is licensed under AGPL-3.0. Some bundled assets also appear in OpenDoodler. See the third-party notices for attribution.',
                      'MBSketch مرخّص بموجب AGPL-3.0. تظهر بعض الأصول المرفقة أيضًا في OpenDoodler. راجع إشعارات الطرف الثالث للاطّلاع على الإسناد.',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  t(
                    'Built with Flutter. Source notices are available in Open-source licenses.',
                    'مبني باستخدام Flutter. إشعارات المصدر متاحة ضمن تراخيص المصادر المفتوحة.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ] else ...[
                Text(
                  t('Current release', 'الإصدار الحالي'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                _ReleaseCard(entry: current, current: true, ar: ar),
                const SizedBox(height: 24),
                Text(
                  t('Release archive', 'أرشيف الإصدارات'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  t(
                    'A record of what changed. Installing an older version requires its saved build or source revision.',
                    'سجل لما تغيّر في كل إصدار. تثبيت إصدار أقدم يحتاج ملف تثبيته المحفوظ أو نسخة الكود الخاصة به.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                for (final entry in releases.skip(1))
                  _ReleaseCard(entry: entry, current: false, ar: ar),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({
    required this.entry,
    required this.current,
    required this.ar,
  });
  final ReleaseEntry entry;
  final bool current, ar;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: current ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: ExpansionTile(
        key: PageStorageKey(entry.version),
        initiallyExpanded: current,
        leading: Icon(
          current ? Icons.auto_awesome_outlined : Icons.history,
          color: colors.primary,
        ),
        title: Text(
          '${ar ? 'الإصدار' : 'Version'} ${entry.version}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          current
              ? (ar ? 'الإصدار المثبّت' : 'Installed release')
              : (ar ? 'عرض التغييرات' : 'View changes'),
        ),
        childrenPadding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
        children: [
          for (final change in ar ? entry.arabic : entry.english)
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
                    child: Text(change, style: const TextStyle(height: 1.5)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
