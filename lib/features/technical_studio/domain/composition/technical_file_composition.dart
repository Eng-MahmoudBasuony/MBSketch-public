part of 'technical_board_composer.dart';

extension _TechnicalFileComposition on _BoardBuilder {
  Future<void> file(FileContent file) async {
    final chrome = newId(),
        measured = await art.load(
          textGraphic(file.code.source, code: file.code),
        );
    var wide = measured.size.width > TechnicalFileLayout.source.width - 42;
    // Full project-relative labels are document content, not truncatable UI
    // chrome. Reuse the existing wide toolbar when a file label needs room.
    for (final label in file.files) {
      final artLabel = await art.load(
        textGraphic(
          label,
          size: TechnicalFileLayout.treeLabelFontSize,
          bold: label == file.filename,
        ),
      );
      if (artLabel.size.width > TechnicalFileLayout.treeLabelWidth) wide = true;
    }
    final window = wide
        ? TechnicalFileLayout.wideEditor
        : TechnicalFileLayout.editor;
    await editorWindow(
      window,
      file.filename,
      chrome,
      sidebarWidth: wide ? null : TechnicalFileLayout.sidebar.width + 5,
    );
    if (!wide) {
      frame(
        TechnicalFileLayout.sidebar,
        name: t('Project files', 'ملفات المشروع'),
        fill: 0xfff2f3f3,
        stroke: 0xfff2f3f3,
        radius: 2,
        group: chrome,
        duration: 0,
      );
      await text(
        t('Project', 'المشروع'),
        TechnicalFileLayout.projectName,
        size: 24,
        bold: true,
        group: chrome,
      );
      line(
        const Offset(45, 158),
        const Offset(51, 164),
        technicalInk,
        group: chrome,
      );
      line(
        const Offset(51, 164),
        const Offset(57, 158),
        technicalInk,
        group: chrome,
      );
      for (final entry in file.files.indexed) {
        final y =
            TechnicalFileLayout.treeTop +
            entry.$1 * TechnicalFileLayout.treePitch;
        if (entry.$2 == file.filename) {
          frame(
            TechnicalFileLayout.treeSelection.shift(Offset(0, y - 5)),
            name: entry.$2,
            fill: 0xffd6e6f1,
            stroke: 0xffd6e6f1,
            radius: 1,
            group: chrome,
            duration: 0,
          );
        }
        fileIcon(
          Rect.fromLTWH(51, y, 22, 27),
          chrome,
          folder: entry.$2.endsWith('/'),
        );
        await text(
          entry.$2,
          Rect.fromLTWH(83, y, TechnicalFileLayout.treeLabelWidth, 29),
          size: TechnicalFileLayout.treeLabelFontSize,
          bold: entry.$2 == file.filename,
          group: chrome,
        );
      }
      line(
        Offset(TechnicalFileLayout.sidebar.right + 2, window.top + 35),
        Offset(TechnicalFileLayout.sidebar.right + 2, window.bottom - 4),
        0xffd3dadd,
        group: chrome,
      );
    } else {
      for (final entry in file.files.indexed) {
        final chip = 824 / file.files.length;
        await text(
          entry.$2,
          Rect.fromLTWH(68 + entry.$1 * chip, 144, chip - 12, 24),
          size: 20,
          group: chrome,
        );
      }
    }
    final source = await codeBlock(
      file.code,
      wide ? TechnicalFileLayout.wideSource : TechnicalFileLayout.source,
      newId(),
      numbers: !wide,
      minimumCodePixels: wide
          ? technicalCodePixelsAt480
          : technicalContextCodePixelsAt480,
    );
    if (wide) {
      final labels = [
        for (var i = 1; i <= file.code.source.split('\n').length; i++) '$i',
      ].join('\n');
      final g = await text(
        labels,
        TechnicalFileLayout.wideNumbers,
        size: 28,
        code: CodeText(labels, CodeLanguage.plain),
        languages: source.languageFonts,
        color: 0xff82908f,
        group: source.groupId,
      );
      graphics.remove(source);
      graphics.add(source);
      if (g.id == source.id) throw StateError('Duplicate source identity');
    }
    final occupied = await sourceLines(source), placed = <Rect>[];
    for (final entry in file.annotations.indexed) {
      final note = entry.$2, target = await sourceQuoteRect(source, note.quote);
      var marked = target;
      final row =
          file.code.source
              .substring(0, file.code.source.indexOf(note.quote))
              .split('\n')
              .length -
          1;
      final lines = file.code.source.split('\n');
      if (lines[row].trimRight().endsWith(':')) {
        final indentation = lines[row].length - lines[row].trimLeft().length;
        var end = row + 1;
        while (end < lines.length &&
            (lines[end].trim().isEmpty ||
                lines[end].length - lines[end].trimLeft().length >
                    indentation)) {
          end++;
        }
        marked = Rect.fromLTWH(
          source.x - 3,
          target.top,
          source.width + 6,
          source.height / lines.length * (end - row),
        );
      }
      final group = newId(),
          ink = entry.$1 == 0 ? technicalGold : technicalTeal;
      final footerY = math.max(source.rect.bottom + 10, window.bottom - 96);
      final candidates = <Rect>[
        if (!wide && entry.$1 > 0) const Rect.fromLTWH(45, 407, 168, 99),
        Rect.fromLTWH(
          window.right - 188,
          (target.center.dy - 42).clamp(window.top + 68, window.bottom - 100),
          170,
          86,
        ),
        if (!wide) Rect.fromLTWH(45, 407, 168, 99),
        Rect.fromLTWH(250 + entry.$1 * 330, footerY, 310, 82),
        Rect.fromLTWH(window.right - 188, window.top + 48, 170, 86),
      ];
      Rect? chosen;
      String? label;
      var measuredAside = false;
      for (final candidate in candidates) {
        if (candidate.bottom > window.bottom - 8 ||
            occupied.any((r) => r.inflate(7).overlaps(candidate)) ||
            placed.any((r) => r.inflate(8).overlaps(candidate))) {
          continue;
        }
        try {
          label = await wrappedLabel(note.label, candidate.size, 25);
          chosen = candidate;
          break;
        } on TechnicalLayoutFailure {
          continue;
        }
      }
      // A short source can leave a genuine aside wider than the fixed note
      // slots. Measure complete final-font ink before reserving its bounds;
      // a theoretical 86-unit box need not force readable labels into a footer.
      final asideLeft =
          occupied.fold<double>(
            source.rect.left,
            (right, row) => math.max(right, row.right),
          ) +
          TechnicalLabelLayout.sourceAsideGap;
      final asideSize = Size(
        window.right - TechnicalFileLayout.annotationRightInset - asideLeft,
        TechnicalFileLayout.annotationHeight,
      );
      if ((chosen == null || chosen.top > source.rect.bottom + 8) &&
          asideSize.width > 0) {
        try {
          final wrapped = await wrappedLabel(note.label, asideSize, 25);
          final graphic = textGraphic(wrapped, size: 25, title: true);
          final artwork = await art.load(graphic);
          if (!active()) throw const FormatException('stale_project');
          final fit = checkedTextScale(graphic, artwork, asideSize);
          final size = artwork.size * fit;
          final bounds = Rect.fromLTWH(
            asideLeft,
            (target.center.dy - size.height / 2).clamp(
              window.top + 68,
              window.bottom - 8 - size.height,
            ),
            size.width,
            size.height,
          );
          if (!occupied.any((r) => r.inflate(7).overlaps(bounds)) &&
              !placed.any((r) => r.inflate(8).overlaps(bounds))) {
            chosen = bounds;
            label = wrapped;
            measuredAside = true;
          }
        } on TechnicalLayoutFailure {
          // Keep the established fallback slots and their minimum-size gate.
        }
      }
      if (chosen == null) {
        throw TechnicalLayoutFailure(note.label, window.size, source.rect.size);
      }
      placed.add(chosen);
      await text(
        label!,
        chosen,
        size: 25,
        title: true,
        color: ink,
        group: group,
      );
      sourceHighlight(source, marked, ink, group: group);
      final onLeft = chosen.center.dx < target.center.dx;
      if (chosen.top > source.rect.bottom + 8) {
        // A footer annotation can approach upward below its quoted source
        // instead of doubling back through the final line.
        final anchor = marked.bottomCenter + const Offset(0, 14);
        curve(
          chosen.topCenter -
              const Offset(0, TechnicalLabelLayout.connectorTextGap),
          anchor,
          ink,
          group: group,
          via: [
            Offset(
              anchor.dx,
              chosen.top - 2 * TechnicalLabelLayout.connectorTextGap,
            ),
          ],
        );
      } else if (onLeft) {
        // Cross the number gutter below the complete source, then approach the
        // highlighted range from empty paper on its right. No line number is
        // treated as expendable space for an annotation.
        final anchor = marked.centerRight + const Offset(16, 0);
        final corridor = window.bottom - 6;
        final routeX = math.max(source.rect.right + 18, anchor.dx + 24);
        curve(
          chosen.bottomCenter,
          anchor,
          ink,
          group: group,
          via: [
            Offset(chosen.center.dx, corridor),
            Offset(routeX, corridor),
            Offset(routeX, anchor.dy),
          ],
        );
      } else {
        final lineRect = await sourceLineRect(source, note.quote);
        if (!measuredAside) {
          // Preserve existing successfully placed notes and their routes.
          curve(
            chosen.centerLeft,
            Offset(
              math.max(marked.right, lineRect.right) + 16,
              target.center.dy,
            ),
            ink,
            group: group,
          );
          continue;
        }
        final from =
            chosen.centerLeft -
            const Offset(TechnicalLabelLayout.connectorTextGap, 0);
        final to = Offset(
          math.max(marked.right, lineRect.right) + 16,
          target.center.dy,
        );
        // Use the established straight-stroke representation for a row-aligned
        // aside. A cubic's minimum reach can curl back into nearby lettering.
        if ((from.dy - to.dy).abs() < .001) {
          line(from, to, ink, arrow: true, group: group);
        } else {
          curve(
            from,
            to,
            ink,
            group: group,
            via: [Offset(from.dx, target.center.dy)],
          );
        }
      }
    }
  }
}
