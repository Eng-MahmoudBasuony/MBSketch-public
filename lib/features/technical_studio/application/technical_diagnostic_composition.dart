part of 'technical_board_composer.dart';

extension _TechnicalDiagnosticComposition on _BoardBuilder {
  Future<void> diagnostic(DiagnosticContent error) async {
    final terminal = newId();
    surface(
      TechnicalDiagnosticLayout.terminal,
      name: t('Terminal', 'الطرفية'),
      fill: 0xff171c21,
      stroke: 0xff596369,
      group: terminal,
    );
    trafficLights(TechnicalDiagnosticLayout.terminal, terminal);
    await text(
      t('Terminal', 'الطرفية'),
      Rect.fromLTWH(330, 125, 300, 27),
      size: 24,
      color: 0xffdce3e5,
      centered: true,
      group: terminal,
    );
    line(
      const Offset(31, 158),
      const Offset(929, 158),
      0xff566168,
      group: terminal,
    );
    await text(
      error.filename,
      TechnicalDiagnosticLayout.filename,
      size: 28,
      code: CodeText(error.filename, CodeLanguage.plain),
      color: 0xffe7ecee,
      group: terminal,
    );
    await text(
      error.diagnostic,
      TechnicalDiagnosticLayout.diagnostic,
      size: 28,
      code: CodeText(error.diagnostic, CodeLanguage.plain),
      color: 0xffff8e8e,
      group: terminal,
    );
    final before = newId(), after = newId();
    frame(
      TechnicalDiagnosticLayout.before,
      name: t('Before', 'قبل'),
      fill: 0xfffffafa,
      stroke: 0xffde7775,
      radius: 15,
      group: before,
    );
    frame(
      TechnicalDiagnosticLayout.after,
      name: t('After', 'بعد'),
      fill: 0xfff5fcfa,
      stroke: technicalTeal,
      radius: 15,
      group: after,
    );
    await text(
      t('Before', 'قبل'),
      TechnicalDiagnosticLayout.beforeLabel,
      size: 30,
      title: true,
      group: before,
    );
    await text(
      t('After', 'بعد'),
      TechnicalDiagnosticLayout.afterLabel,
      size: 30,
      title: true,
      group: after,
    );
    final changed = changedCodeIdentifier(
      error.before.source,
      error.after.source,
    );
    final original = await codeBlock(
      error.before,
      TechnicalDiagnosticLayout.beforeSource,
      before,
      numbers: false,
      emphasis: changed == null
          ? const []
          : [
              TextFormatRun(
                start: changed.beforeStart,
                length: changed.beforeLength,
                underline: true,
                color: CodeText.stringInk,
              ),
            ],
    );
    final corrected = await codeBlock(
      error.after,
      TechnicalDiagnosticLayout.afterSource,
      after,
      numbers: false,
      emphasis: changed == null
          ? const []
          : [
              TextFormatRun(
                start: changed.afterStart,
                length: changed.afterLength,
                underline: true,
                color: technicalTeal,
              ),
            ],
    );
    final reason = newId();
    await text(
      await wrappedLabel(
        error.explanation,
        TechnicalDiagnosticLayout.explanation.size,
        25,
      ),
      TechnicalDiagnosticLayout.explanation,
      size: 25,
      title: true,
      group: reason,
    );
    if (changed != null) {
      final beforeRect = await sourceRangeRect(
        original,
        changed.beforeStart,
        changed.beforeLength,
      );
      final afterRect = await sourceRangeRect(
        corrected,
        changed.afterStart,
        changed.afterLength,
      );
      sourceHighlight(original, beforeRect, CodeText.stringInk, group: reason);
      sourceHighlight(corrected, afterRect, technicalTeal, group: reason);
      curve(
        TechnicalDiagnosticLayout.explanation.centerLeft,
        beforeRect.centerLeft - const Offset(14, 0),
        technicalGold,
        group: reason,
        via: [
          Offset(
            original.x - 18,
            TechnicalDiagnosticLayout.explanation.center.dy,
          ),
          Offset(original.x - 18, beforeRect.center.dy),
        ],
      );
    }
    line(
      const Offset(469, 451),
      const Offset(491, 451),
      technicalInk,
      arrow: true,
      group: reason,
    );
  }
}
