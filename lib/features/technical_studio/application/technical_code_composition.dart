part of 'technical_board_composer.dart';

extension _TechnicalCodeComposition on _BoardBuilder {
  Future<void> codeOutput(CodeOutputContent code) async {
    final chrome = newId();
    await editorWindow(TechnicalCodeLayout.editor, code.filename, chrome);
    final source = await codeBlock(
      code.code,
      TechnicalCodeLayout.source,
      newId(),
    );
    final outputGroup = newId();
    surface(
      TechnicalCodeLayout.output,
      name: t('Output', 'الناتج'),
      fill: 0xffe5e8e8,
      stroke: technicalInk,
      group: outputGroup,
    );
    frame(
      Rect.fromLTWH(306, 478, 480, 48),
      name: code.output,
      fill: technicalInk,
      stroke: technicalInk,
      radius: 5,
      group: outputGroup,
      duration: 0,
    );
    await text(
      t('Output', 'الناتج'),
      TechnicalCodeLayout.outputLabel,
      size: 23,
      title: true,
      group: outputGroup,
    );
    const outputInk = 0xfff4f8f7;
    await text(
      code.output,
      TechnicalCodeLayout.outputSource,
      size: 28,
      code: CodeText(code.output, CodeLanguage.plain),
      color: outputInk,
      // This builder owns the dark output surface. Declare its light ink
      // explicitly so contour drawing uses it too, through the existing text
      // run contract. Ordinary text keeps the document's selected pen.
      emphasis: [
        TextFormatRun(start: 0, length: code.output.length, color: outputInk),
      ],
      group: outputGroup,
    );
    for (final entry in code.annotations.indexed) {
      final note = entry.$2,
          target = await sourceQuoteRect(source, note.quote),
          lineRect = await sourceLineRect(source, note.quote),
          group = newId();

      final rect = entry.$1 == 0
          ? TechnicalCodeLayout.rightNote
          : TechnicalCodeLayout.leftNote;
      final ink = entry.$1 == 0 ? 0xffad7d11 : technicalTeal;
      await text(
        await wrappedLabel(note.label, rect.size, 25),
        rect,
        size: 25,
        title: true,
        color: ink,
        group: group,
      );
      sourceHighlight(
        source,
        target,
        technicalTeal,
        group: group,
        wholeLine: true,
      );
      if (entry.$1 == 0) {
        curve(
          rect.centerLeft,
          lineRect.centerRight + const Offset(16, 0),
          ink,
          group: group,
        );
      } else {
        final anchor = target.bottomCenter + const Offset(0, 14);
        final corridor = TechnicalCodeLayout.editor.bottom + 13;
        curve(
          rect.bottomCenter,
          anchor,
          ink,
          group: group,
          via: [Offset(rect.center.dx, corridor), Offset(anchor.dx, corridor)],
        );
        curve(
          lineRect.bottomRight + const Offset(4, 10),
          TechnicalCodeLayout.output.topCenter,
          technicalTeal,
          group: group,
          arrival: const Offset(0, 1),
        );
      }
    }
  }
}
