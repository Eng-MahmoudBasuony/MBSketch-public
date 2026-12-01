import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import 'widgets/export_summary.dart';

class ExportChoiceState {
  const ExportChoiceState(this.format);
  final String format;
  ExportChoiceState copyWith({String? format}) =>
      ExportChoiceState(format ?? this.format);
}

class ExportChoiceCubit extends Cubit<ExportChoiceState> {
  ExportChoiceCubit(Set<String> formats, {String? initialFormat})
    : available = Set.unmodifiable(formats),
      super(
        ExportChoiceState(
          initialFormat != null && formats.contains(initialFormat)
              ? initialFormat
              : formats.first,
        ),
      );
  final Set<String> available;
  void select(String format) {
    if (available.contains(format)) emit(state.copyWith(format: format));
  }
}

class ExportDialog extends StatelessWidget {
  const ExportDialog({
    super.key,
    required this.settings,
    required this.projectTitle,
    required this.duration,
    required this.mp4,
    required this.proRes,
    this.initialFormat,
    this.onFormatChanged,
    this.outputControls,
    this.headerControls,
    this.canExport = true,
  });
  final ProjectSettings settings;
  final String projectTitle;
  final double duration;
  final bool mp4, proRes;
  final String? initialFormat;
  final ValueChanged<String>? onFormatChanged;
  final Widget? outputControls, headerControls;
  final bool canExport;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => ExportChoiceCubit({
      if (settings.isTransparent && proRes && settings.movCodec.supportsAlpha)
        'mov',
      if (mp4 && !settings.isTransparent) 'mp4',
      if (proRes &&
          (!settings.isTransparent || settings.movCodec.supportsAlpha))
        'mov',
      'zip',
    }, initialFormat: initialFormat),
    child: BlocBuilder<ExportChoiceCubit, ExportChoiceState>(
      builder: (context, state) {
        final ar = Localizations.localeOf(context).languageCode == 'ar';
        String t(String en, String arabic) => ar ? arabic : en;
        final colors = Theme.of(context).colorScheme;
        Widget option(
          String id,
          IconData icon,
          String title,
          String subtitle,
          String badge,
          String? disabled,
        ) {
          final selected = state.format == id;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              selected: selected,
              enabled: disabled == null,
              child: Material(
                color: selected
                    ? colors.primaryContainer.withValues(alpha: .35)
                    : colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: selected ? colors.primary : colors.outlineVariant,
                    width: selected ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: disabled == null
                      ? () {
                          context.read<ExportChoiceCubit>().select(id);
                          onFormatChanged?.call(id);
                        }
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          icon,
                          color: disabled == null
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                disabled ?? subtitle,
                                style: TextStyle(
                                  color: disabled == null
                                      ? colors.onSurfaceVariant
                                      : colors.error,
                                  height: 1.4,
                                ),
                              ),
                              if (disabled == null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  badge,
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          selected
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: selected ? colors.primary : colors.outline,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Icon(Icons.movie_creation_outlined, color: colors.primary),
              const SizedBox(width: 12),
              Expanded(child: Text(t('Export your project', 'تصدير مشروعك'))),
            ],
          ),
          content: SizedBox(
            width: 640,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    projectTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  ?headerControls,
                  ?outputControls,
                  const SizedBox(height: 8),
                  ExportSummary(settings: settings, duration: duration),
                  const SizedBox(height: 16),
                  Text(
                    t(
                      'Choose the format that fits your next step.',
                      'اختر الصيغة الأنسب لاستخدامك.',
                    ),
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  option(
                    'mp4',
                    Icons.play_circle_outline,
                    'MP4 · H.264',
                    t(
                      'Ready to share on social media or play on most devices.',
                      'للمشاركة على المنصات وتشغيل الفيديو على معظم الأجهزة.',
                    ),
                    t(
                      'Compact video • Includes audio',
                      'فيديو بحجم مناسب • يشمل الصوت',
                    ),
                    settings.isTransparent
                        ? t(
                            'MP4 cannot preserve transparency. Choose MOV or PNG.',
                            'MP4 لا يحفظ الشفافية. اختر MOV أو PNG.',
                          )
                        : !mp4
                        ? t(
                            'Unavailable on this platform.',
                            'غير متاح على هذه المنصة.',
                          )
                        : null,
                  ),
                  option(
                    'mov',
                    Icons.video_file_outlined,
                    'MOV · ${settings.movCodec.label}',
                    t(
                      'High-quality video for editing in Final Cut and other editors.',
                      'فيديو عالي الجودة للمونتاج في Final Cut وبرامج التحرير.',
                    ),
                    settings.isTransparent
                        ? t(
                            'Transparent background • Includes audio',
                            'خلفية شفافة • يشمل الصوت',
                          )
                        : t(
                            'Editing quality • Larger file • Includes audio',
                            'جودة للمونتاج • حجم أكبر • يشمل الصوت',
                          ),
                    settings.isTransparent && !settings.movCodec.supportsAlpha
                        ? t(
                            'Choose ProRes 4444 in Project Settings for alpha.',
                            'اختار ProRes 4444 في إعدادات المشروع للشفافية.',
                          )
                        : !proRes
                        ? t(
                            'Unavailable on this platform.',
                            'غير متاح على هذه المنصة.',
                          )
                        : null,
                  ),
                  option(
                    'zip',
                    Icons.photo_library_outlined,
                    t('PNG frames · ZIP', 'إطارات PNG · ZIP'),
                    t(
                      'A numbered image sequence for compositing and animation workflows.',
                      'تسلسل صور مرقّم للتركيب والتحريك داخل برامج المونتاج.',
                    ),
                    settings.isTransparent
                        ? t(
                            'Preserves transparency • No audio',
                            'يحفظ الشفافية • بدون صوت',
                          )
                        : t(
                            'Lossless images • No audio',
                            'صور بدون فقد جودة • بدون صوت',
                          ),
                    null,
                  ),
                  Text(
                    t(
                      'You’ll choose the file name and destination after rendering.',
                      'ستختار اسم الملف ومكان حفظه بعد تجهيز التصدير.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          actionsPadding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 20),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('Cancel', 'إلغاء')),
            ),
            FilledButton.icon(
              onPressed: canExport
                  ? () => Navigator.pop(context, state.format)
                  : null,
              icon: const Icon(Icons.file_download_outlined),
              label: Text(t('Start export', 'بدء التصدير')),
            ),
          ],
        );
      },
    ),
  );
}

class ExportProgressContent extends StatelessWidget {
  const ExportProgressContent({super.key, required this.progress});
  final double progress;
  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Icon(Icons.movie_creation_outlined, size: 42, color: colors.primary),
          const SizedBox(height: 20),
          Text(
            '${(progress.clamp(0, 1) * 100).round()}%',
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress < 1 ? progress.clamp(0, 1) : null,
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            progress < 1
                ? (ar
                      ? 'جارٍ تجهيز إطارات مشروعك…'
                      : 'Rendering your project frames…')
                : (ar
                      ? 'جارٍ إنهاء وتجهيز ملف التصدير…'
                      : 'Finalizing the export file…'),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            ar
                ? 'سيظهر اختيار مكان الحفظ بعد اكتمال التجهيز.'
                : 'Choose where to save when rendering is complete.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
