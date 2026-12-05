import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../../../domain/sync_document.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class SceneSyncCueCard extends StatelessWidget {
  const SceneSyncCueCard({
    super.key,
    required this.cue,
    required this.name,
    required this.transcript,
    required this.selected,
    required this.busy,
    required this.onSelect,
    required this.onEdit,
    required this.onLink,
    required this.onFieldValidity,
  });
  final SyncCue cue;
  final String name;
  final SpeechTranscript transcript;
  final bool selected, busy;
  final ValueChanged<bool> onSelect;
  final ValueChanged<SyncCue> onEdit;
  final void Function(int?, int?) onLink;
  final void Function(String, bool) onFieldValidity;
  @override
  Widget build(BuildContext context) {
    final first = cue.firstWord.clamp(0, transcript.words.length - 1);
    final last = cue.lastWord.clamp(first, transcript.words.length - 1);
    final phrase = transcript.words
        .sublist(first, last + 1)
        .map((w) => w.text)
        .join(' ');
    String? timing(String? text) {
      final error = validateSyncNumber(text, maximum: 3600);
      return error == null ? null : context.localizeMessage(error);
    }

    String? word(String? text) {
      final error = validateSyncNumber(
        text,
        maximum: (transcript.words.length - 1).toDouble(),
        integer: true,
      );
      return error == null ? null : context.localizeMessage(error);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: selected,
              onChanged: busy ? null : (v) => onSelect(v ?? false),
              title: AppText(name),
              subtitle: AppText(
                cue.isEmphasis ? context.l10n.penEmphasis : phrase,
              ),
            ),
            if (cue.reason.isNotEmpty) AppText.caption(cue.reason),
            Row(
              children: [
                Expanded(
                  child: NumericField(
                    label: context.l10n.startS,
                    value: cue.start,
                    enabled: !busy,
                    validator: timing,
                    onValidityChanged: (valid) =>
                        onFieldValidity('${cue.id}:start', valid),
                    onChanged: (v) =>
                        onEdit(cue.copyWith(start: v, pinStart: true)),
                  ),
                ),
                AppIconButton(
                  tooltip: context.l10n.pinStart,
                  onPressed: busy
                      ? null
                      : () => onEdit(cue.copyWith(pinStart: !cue.pinStart)),
                  icon: Icon(cue.pinStart ? Icons.lock : Icons.lock_open),
                ),
                Expanded(
                  child: NumericField(
                    label: context.l10n.durationS,
                    validator: timing,
                    onValidityChanged: (valid) =>
                        onFieldValidity('${cue.id}:duration', valid),
                    value: cue.duration,
                    enabled: !busy,
                    onChanged: (v) =>
                        onEdit(cue.copyWith(duration: v, pinDuration: true)),
                  ),
                ),
                AppIconButton(
                  tooltip: context.l10n.pinDuration,
                  onPressed: busy
                      ? null
                      : () =>
                            onEdit(cue.copyWith(pinDuration: !cue.pinDuration)),
                  icon: Icon(cue.pinDuration ? Icons.lock : Icons.lock_open),
                ),
              ],
            ),
            if (cue.isEmphasis)
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<SyncEmphasis>(
                      key: ValueKey(cue.emphasis),
                      initialValue: cue.emphasis,
                      decoration: InputDecoration(
                        labelText: context.l10n.emphasis,
                      ),
                      items: [
                        for (final type in SyncEmphasis.values)
                          DropdownMenuItem(
                            value: type,
                            child: AppText(switch (type) {
                              SyncEmphasis.none => context.l10n.noneLabel,
                              SyncEmphasis.underline => context.l10n.underline,
                              SyncEmphasis.ring => context.l10n.circle,
                              SyncEmphasis.corners => context.l10n.cardCorners,
                              SyncEmphasis.pointer => context.l10n.shortPointer,
                            }),
                          ),
                      ],
                      onChanged: busy
                          ? null
                          : (v) {
                              if (v != null) {
                                onEdit(
                                  cue.copyWith(emphasis: v, pinEmphasis: true),
                                );
                              }
                            },
                    ),
                  ),
                  AppIconButton(
                    tooltip: context.l10n.pinEmphasis,
                    onPressed: busy
                        ? null
                        : () => onEdit(
                            cue.copyWith(pinEmphasis: !cue.pinEmphasis),
                          ),
                    icon: Icon(cue.pinEmphasis ? Icons.lock : Icons.lock_open),
                  ),
                ],
              ),
            if (!cue.isEmphasis)
              Row(
                children: [
                  Expanded(
                    child: NumericField(
                      label: context.l10n.firstSpokenWord,
                      validator: word,
                      onValidityChanged: (valid) =>
                          onFieldValidity('${cue.id}:first', valid),
                      value: first.toDouble(),
                      enabled: !busy,
                      onChanged: (v) => onLink(v.round(), null),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: NumericField(
                      label: context.l10n.lastSpokenWord,
                      validator: word,
                      onValidityChanged: (valid) =>
                          onFieldValidity('${cue.id}:last', valid),
                      value: last.toDouble(),
                      enabled: !busy,
                      onChanged: (v) => onLink(null, v.round()),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
