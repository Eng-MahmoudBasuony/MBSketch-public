import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/export_session/presentation/export_progress/export_session_cubit.dart';
import 'package:mbsketch/core/media/export/export_artifact.dart';
import 'package:mbsketch/features/export_session/presentation/export_progress/export_session_progress_dialog.dart';

void main() {
  testWidgets('cancel is disabled while the encoded file is being saved', (
    tester,
  ) async {
    final encoding = Completer<ExportArtifact>();
    final saving = Completer<ExportDeliveryResult>();
    final session = ExportSessionCubit(
      encode: (_, _) => encoding.future,
      deliver: (_, _) => saving.future,
    );
    await tester.pumpWidget(
      MaterialApp(home: ExportSessionProgressDialog(session: session)),
    );
    final running = session.run();
    await tester.pump();
    final cancel = find.widgetWithText(TextButton, 'Cancel export');

    expect(find.text('Exporting video'), findsOneWidget);
    expect(tester.widget<TextButton>(cancel).onPressed, isNotNull);
    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);

    encoding.complete(MemoryExportArtifact(Uint8List(1)));
    await tester.pump();

    expect(find.text('Saving export'), findsOneWidget);
    expect(tester.widget<TextButton>(cancel).onPressed, isNull);

    saving.complete(const ExportDeliveryResult.saved());
    expect(await running, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(session.isClosed, isFalse);
    await session.close();
  });
}
