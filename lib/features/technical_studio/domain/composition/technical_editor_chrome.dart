part of 'technical_board_composer.dart';

extension _TechnicalEditorChrome on _BoardBuilder {
  void trafficLights(Rect rect, String group) {
    for (final entry in [0xffef6c60, 0xffedbd43, 0xff68b97c].indexed) {
      frame(
        Rect.fromCircle(
          center: Offset(
            rect.left + 21 + entry.$1 * TechnicalWindowLayout.dotPitch,
            rect.top + TechnicalWindowLayout.headerHeight / 2,
          ),
          radius: TechnicalWindowLayout.dotRadius,
        ),
        name: t('Window control', 'زر النافذة'),
        fill: entry.$2,
        stroke: entry.$2,
        radius: TechnicalWindowLayout.dotRadius,
        group: group,
        duration: 0,
      );
    }
  }

  Future<void> editorWindow(
    Rect rect,
    String filename,
    String group, {
    double? sidebarWidth,
  }) async {
    surface(
      rect,
      name: filename,
      fill: 0xffeff0f1,
      stroke: technicalInk,
      group: group,
    );
    frame(
      Rect.fromLTWH(
        rect.left + 3,
        rect.top + TechnicalWindowLayout.headerHeight,
        rect.width - 6,
        rect.height - TechnicalWindowLayout.headerHeight - 3,
      ),
      name: filename,
      fill: 0xffffffff,
      stroke: 0xffffffff,
      radius: 2,
      group: group,
      duration: 0,
    );
    trafficLights(rect, group);
    final tabLeft = sidebarWidth == null
        ? rect.left + 86
        : rect.left + sidebarWidth + 3;
    final filenameArt = await art.load(
      textGraphic(filename, size: 23, bold: true),
    );
    final tabWidth = math.min(
      math.max(
        TechnicalWindowLayout.preferredTabWidth,
        filenameArt.size.width + TechnicalWindowLayout.tabTextInset,
      ),
      rect.right - tabLeft - TechnicalWindowLayout.tabRightMargin,
    );
    frame(
      Rect.fromLTWH(
        tabLeft,
        rect.top + 3,
        tabWidth,
        TechnicalWindowLayout.headerHeight - 3,
      ),
      name: filename,
      fill: 0xffffffff,
      stroke: 0xffd1d7da,
      radius: 2,
      group: group,
      duration: 0,
    );
    fileIcon(Rect.fromLTWH(tabLeft + 12, rect.top + 9, 13, 17), group);
    await text(
      filename,
      Rect.fromLTWH(
        tabLeft + 34,
        rect.top + 7,
        tabWidth - TechnicalWindowLayout.tabTextInset,
        26,
      ),
      size: 23,
      bold: true,
      group: group,
    );
    final close = Offset(tabLeft + tabWidth - 17, rect.top + 17);
    line(
      close - const Offset(4, 4),
      close + const Offset(4, 4),
      0xff899395,
      group: group,
    );
    line(
      close + const Offset(-4, 4),
      close + const Offset(4, -4),
      0xff899395,
      group: group,
    );
    line(
      Offset(rect.left + 3, rect.top + TechnicalWindowLayout.headerHeight),
      Offset(rect.right - 3, rect.top + TechnicalWindowLayout.headerHeight),
      TechnicalWindowLayout.headerRule,
      group: group,
    );
    line(
      Offset(tabLeft + 8, rect.top + TechnicalWindowLayout.headerHeight - 1),
      Offset(
        tabLeft + tabWidth - 8,
        rect.top + TechnicalWindowLayout.headerHeight - 1,
      ),
      technicalGold,
      group: group,
    );
  }

  void fileIcon(Rect rect, String group, {bool folder = false}) {
    if (folder) {
      final path =
          'M2,5 L${rect.width * .43},5 L${rect.width * .56},2 L${rect.width - 2},2 '
          'L${rect.width - 2},${rect.height - 2} L2,${rect.height - 2} Z';
      graphics.add(
        Graphic(
          name: t('Folder', 'مجلد'),
          groupId: group,
          x: rect.left,
          y: rect.top,
          width: rect.width,
          height: rect.height,
          duration: .2,
          svg:
              '<svg xmlns="http://www.w3.org/2000/svg" width="${rect.width}" height="${rect.height}">'
              '<path d="$path" fill="#d9e4e5" stroke="#879295" stroke-width="1.5"/></svg>',
        ),
      );
    } else {
      final fold = rect.width * .3;
      graphics.add(
        Graphic(
          name: t('File', 'ملف'),
          groupId: group,
          x: rect.left,
          y: rect.top,
          width: rect.width,
          height: rect.height,
          duration: .2,
          svg:
              '<svg xmlns="http://www.w3.org/2000/svg" width="${rect.width}" height="${rect.height}">'
              '<path d="M2,2 H${rect.width - fold} L${rect.width - 2},$fold V${rect.height - 2} H2 Z '
              'M${rect.width - fold},2 V$fold H${rect.width - 2}" fill="white" stroke="#637277" stroke-width="1.7"/></svg>',
        ),
      );
    }
  }
}
