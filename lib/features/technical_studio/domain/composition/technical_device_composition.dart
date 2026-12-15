part of 'technical_board_composer.dart';

extension _TechnicalDeviceComposition on _BoardBuilder {
  Future<void> device(DeviceContent device) async {
    final chrome = newId();
    frame(
      TechnicalDeviceLayout.shadow,
      name: t('Device shadow', 'ظل الجهاز'),
      fill: 0xffd8dbdb,
      stroke: 0xffd8dbdb,
      radius: 42,
      group: chrome,
      duration: 0,
    );
    surface(
      TechnicalDeviceLayout.phone,
      name: t('Full device', 'الجهاز كاملًا'),
      fill: 0xff151a1e,
      stroke: 0xff1d2326,
      radius: 42,
      group: chrome,
    );
    frame(
      TechnicalDeviceLayout.bezel,
      name: t('Device bezel', 'إطار الجهاز'),
      fill: 0xff13191d,
      stroke: 0xff919799,
      radius: 39,
      group: chrome,
    );
    frame(
      TechnicalDeviceLayout.screen,
      name: t('Full screen', 'الشاشة كاملة'),
      fill: 0xffffffff,
      stroke: 0xff171d21,
      radius: 33,
      group: chrome,
    );
    for (final side in [
      Rect.fromLTWH(63, 170, 4, 34),
      Rect.fromLTWH(63, 214, 4, 34),
      Rect.fromLTWH(323, 192, 4, 53),
    ]) {
      frame(
        side,
        name: t('Device side control', 'زر جانبي'),
        fill: 0xff4d5356,
        stroke: 0xff353c40,
        radius: 2,
        group: chrome,
      );
    }
    frame(
      TechnicalDeviceLayout.notch,
      name: t('Device notch', 'فتحة الجهاز'),
      fill: 0xff141a1d,
      stroke: 0xff141a1d,
      radius: 10,
      group: chrome,
      duration: 0,
    );
    frame(
      TechnicalDeviceLayout.speaker,
      name: t('Speaker', 'سماعة'),
      fill: 0xff555d61,
      stroke: 0xff555d61,
      radius: 1,
      group: chrome,
      duration: 0,
    );
    frame(
      TechnicalDeviceLayout.camera,
      name: t('Camera', 'كاميرا'),
      fill: 0xff374347,
      stroke: 0xff58676d,
      radius: 3,
      group: chrome,
      duration: 0,
    );
    frame(
      TechnicalDeviceLayout.home,
      name: t('Home indicator', 'مؤشر الشاشة'),
      fill: technicalInk,
      stroke: technicalInk,
      radius: 2,
      group: chrome,
      duration: 0,
    );
    for (var i = 0; i < 3; i++) {
      line(
        TechnicalDeviceLayout.menu.topLeft + Offset(0, i * 5),
        TechnicalDeviceLayout.menu.topRight + Offset(0, i * 5),
        0xff637b7e,
        group: chrome,
      );
    }
    final heading = newId();
    await text(
      device.app,
      TechnicalDeviceLayout.app,
      size: 32,
      bold: true,
      group: heading,
    );
    await text(
      device.section,
      TechnicalDeviceLayout.section,
      size: 24,
      color: 0xff7a888c,
      group: heading,
    );
    final pitch = TechnicalDeviceLayout.rows.height / device.rows.length;
    for (final entry in device.rows.indexed) {
      final row = entry.$2,
          group = newId(),
          y = TechnicalDeviceLayout.rows.top + entry.$1 * pitch;
      final card = Rect.fromLTWH(
        TechnicalDeviceLayout.rows.left,
        y,
        TechnicalDeviceLayout.rows.width,
        pitch - TechnicalDeviceLayout.rowGap,
      );
      frame(
        card,
        name: row.label,
        fill: 0xfffafbfb,
        stroke: 0xffdce2e5,
        radius: 8,
        group: group,
      );
      final check = Rect.fromLTWH(card.left + 10, card.center.dy - 11, 22, 22);
      frame(
        check,
        name: row.label,
        fill: row.checked ? technicalTeal : 0xffffffff,
        stroke: row.checked ? technicalTeal : 0xff9aa6ac,
        radius: 4,
        group: group,
      );
      if (row.checked) {
        line(
          check.topLeft + const Offset(4, 11),
          check.topLeft + const Offset(9, 16),
          0xffffffff,
          group: group,
        );
        line(
          check.topLeft + const Offset(9, 16),
          check.topLeft + const Offset(19, 5),
          0xffffffff,
          group: group,
        );
      }
      await text(
        row.label,
        Rect.fromLTWH(card.left + 43, card.center.dy - 15, card.width - 49, 31),
        size: 22,
        group: group,
      );
    }
    final action = newId(), button = TechnicalDeviceLayout.button;
    surface(
      button,
      name: device.action,
      fill: technicalTeal,
      stroke: technicalTeal,
      radius: 10,
      group: action,
    );
    await text(
      device.action,
      button.deflate(10),
      size: 26,
      bold: true,
      centered: true,
      color: 0xffffffff,
      group: action,
    );
    final detail = newId();
    frame(
      TechnicalDeviceLayout.detail,
      name: t('Readable detail', 'تفصيل واضح'),
      fill: 0xffffffff,
      stroke: 0xff677277,
      radius: 16,
      group: detail,
    );
    await text(
      device.app,
      TechnicalDeviceLayout.detailApp,
      size: 51,
      bold: true,
      group: detail,
    );
    surface(
      TechnicalDeviceLayout.detailButton,
      name: device.action,
      fill: technicalTeal,
      stroke: technicalTeal,
      radius: 24,
      group: detail,
    );
    await text(
      device.action,
      TechnicalDeviceLayout.detailButtonLabel,
      size: 43,
      bold: true,
      centered: true,
      color: 0xffffffff,
      group: detail,
    );
    final focus = newId();
    await text(
      device.explanation,
      TechnicalDeviceLayout.explanation,
      size: 29,
      title: true,
      group: focus,
    );
    final outline = button.inflate(8);
    graphics.add(
      Graphic(
        name: t('Action focus', 'تحديد الفعل'),
        groupId: focus,
        x: outline.left,
        y: outline.top,
        width: outline.width,
        height: outline.height,
        duration: .4,
        svg:
            '<svg xmlns="http://www.w3.org/2000/svg" width="${outline.width}" height="${outline.height}">'
            '<rect x="2" y="2" width="${outline.width - 4}" height="${outline.height - 4}" rx="17" fill="none" stroke="${_hex(technicalGold)}" stroke-width="4"/></svg>',
      ),
    );
    curve(
      outline.centerRight,
      TechnicalDeviceLayout.detail.centerLeft,
      technicalGold,
      group: focus,
    );
    curve(
      TechnicalDeviceLayout.explanation.centerLeft,
      TechnicalDeviceLayout.detailButton.bottomCenter + const Offset(0, 5),
      technicalTeal,
      group: focus,
      arrival: const Offset(0, -1),
    );

    await text(
      t('Full scene', 'المشهد كاملًا'),
      TechnicalDeviceLayout.fullCaption,
      size: 20,
      title: true,
      color: 0xff7c878c,
      centered: true,
      group: chrome,
    );
    await text(
      t('Readable detail', 'تفصيل مقروء'),
      TechnicalDeviceLayout.detailCaption,
      size: 20,
      title: true,
      color: 0xff7c878c,
      centered: true,
      group: detail,
    );
  }
}
