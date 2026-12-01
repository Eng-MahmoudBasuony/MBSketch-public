import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';

class VideoSettingsPanel extends StatelessWidget {
  const VideoSettingsPanel({
    super.key,
    required this.settings,
    required this.onChanged,
    required this.width,
    required this.height,
    required this.timecode,
  });
  final ProjectSettings settings;
  final ValueChanged<ProjectSettings> onChanged;
  final TextEditingController width, height, timecode;
  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String t(String en, String arabic) => ar ? arabic : en;
    final colors = Theme.of(context).colorScheme;
    Widget menu<T>(
      String label,
      T value,
      List<(T, String)> items,
      ValueChanged<T> change,
    ) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: AppMenuField<T>(
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final item in items)
            DropdownMenuItem(
              value: item.$1,
              child: Text(
                item.$2,
                textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(item.$2)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (v) {
          if (v != null) change(v);
        },
      ),
    );
    void dimensions() {
      final w = int.tryParse(width.text), h = int.tryParse(height.text);
      if (validVideoDimensions(w, h)) {
        onChanged(settings.copyWith(videoWidth: w, videoHeight: h));
      }
    }

    Widget dimension(String label, TextEditingController controller) =>
        TextFormField(
          controller: controller,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: '$label (px)'),
          onChanged: (_) => dimensions(),
          validator: (_) =>
              validVideoDimensions(
                int.tryParse(width.text),
                int.tryParse(height.text),
              )
              ? null
              : t(
                  'Even dimensions: 64–8192; max 33.5 MP',
                  'أبعاد زوجية: 64–8192؛ أقصى مساحة 33.5 ميجابكسل',
                ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.primaryContainer.withValues(alpha: .35),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 68,
                height: 52,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: settings.outputSize.aspectRatio,
                    child: Container(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(color: colors.primary, width: 2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('Video format', 'تنسيق الفيديو'),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      '${settings.outputSize.width.round()} × ${settings.outputSize.height.round()} · ${settings.videoRate.label}p',
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        menu<int>(
          t('Quick presets', 'مقاسات جاهزة'),
          -1,
          [
            (
              -1,
              t(
                'Choose a destination or edit dimensions',
                'اختار المنصة أو عدّل الأبعاد',
              ),
            ),
            for (final (i, p) in VideoPreset.all.indexed) (i, p.name),
          ],
          (i) {
            if (i < 0) return;
            final p = VideoPreset.all[i];
            width.text = '${p.width}';
            height.text = '${p.height}';
            onChanged(
              settings.copyWith(videoWidth: p.width, videoHeight: p.height),
            );
          },
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: dimension(t('Width', 'العرض'), width)),
            IconButton(
              tooltip: t('Swap dimensions', 'تبديل الأبعاد'),
              onPressed: () {
                final w = width.text;
                width.text = height.text;
                height.text = w;
                dimensions();
              },
              icon: const Icon(Icons.swap_horiz),
            ),
            Expanded(child: dimension(t('Height', 'الارتفاع'), height)),
          ],
        ),
        menu<VideoRate>(
          t('Frame rate · progressive', 'معدل الإطارات · تدريجي'),
          settings.videoRate,
          [for (final rate in VideoRate.values) (rate, '${rate.label} fps')],
          (rate) => onChanged(settings.copyWith(videoRate: rate)),
        ),
        Text(
          t(
            'Resolution changes keep drawing coordinates. A different aspect ratio changes the visible canvas.',
            'تغيير الدقة يحافظ على إحداثيات الرسم. تغيير نسبة الأبعاد يغيّر مساحة اللوحة الظاهرة.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        FormField<bool>(
          validator: (_) =>
              settings.isTransparent && !settings.movCodec.supportsAlpha
              ? t(
                  'Choose ProRes 4444 or 4444 XQ for transparency.',
                  'اختار ProRes 4444 أو 4444 XQ للشفافية.',
                )
              : null,
          builder: (field) => field.hasError
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    field.errorText!,
                    style: TextStyle(color: colors.error),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        ExpansionTile(
          maintainState: true,
          tilePadding: EdgeInsets.zero,
          title: Text(t('Editing & audio', 'المونتاج والصوت')),
          subtitle: Text(
            '${settings.movCodec.label} · ${settings.audioSampleRate / 1000} kHz',
          ),
          children: [
            menu<MovCodec>(t('MOV codec', 'ترميز MOV'), settings.movCodec, [
              for (final c in MovCodec.values) (c, c.label),
            ], (c) => onChanged(settings.copyWith(movCodec: c))),
            if (settings.isTransparent && !settings.movCodec.supportsAlpha)
              Text(
                t(
                  'Transparency requires ProRes 4444 / 4444 XQ.',
                  'الشفافية تحتاج ProRes 4444 أو 4444 XQ.',
                ),
                style: TextStyle(color: colors.error),
              ),
            Text(
              t(
                'MOV: Rec.709 SDR · MP4: H.264. ProRes does not add HDR or source bit depth.',
                'MOV: Rec.709 SDR · MP4: H.264. اختيار ProRes لا يضيف HDR أو عمق ألوان للمصدر.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            menu<int>(
              t('Audio channels', 'قنوات الصوت'),
              settings.audioChannels,
              [(1, t('Mono', 'أحادي')), (2, t('Stereo', 'ستيريو'))],
              (v) => onChanged(settings.copyWith(audioChannels: v)),
            ),
            menu<int>(
              t('Audio sample rate', 'معدل عينات الصوت'),
              settings.audioSampleRate,
              [(44100, '44.1 kHz'), (48000, '48 kHz'), (96000, '96 kHz · MOV')],
              (v) => onChanged(settings.copyWith(audioSampleRate: v)),
            ),
            TextFormField(
              controller: timecode,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: t(
                  'Starting timecode · NDF · MOV',
                  'تايم كود MOV الابتدائي · NDF',
                ),
                hintText: '00:00:00:00',
              ),
              validator: (v) => validTimecode(v ?? '', settings.videoRate)
                  ? null
                  : t(
                      'Use HH:MM:SS:FF within the selected rate',
                      'استخدم HH:MM:SS:FF ضمن معدل الإطارات المختار',
                    ),
              onChanged: (v) {
                if (validTimecode(v, settings.videoRate)) {
                  onChanged(settings.copyWith(startTimecode: v));
                }
              },
            ),
            const SizedBox(height: 12),
            Text(
              t(
                'Progressive, square pixels. Interlaced, anamorphic, HDR, 360° and stereoscopic projects are not supported.',
                'فيديو تدريجي وبكسلات مربعة. المتداخل والأنامورفيك وHDR و360° والمجسّم غير مدعومة.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ],
    );
  }
}
