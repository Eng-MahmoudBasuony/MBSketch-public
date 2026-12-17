import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/presentation/connection_cubit.dart';
import 'package:mbsketch/features/automation/presentation/connection_dialog.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/l10n/app_strings.dart';

class _Endpoint implements EditorEndpoint, DesktopActivity {
  final events = StreamController<void>.broadcast();
  @override
  Stream<void> get reads => events.stream;
  @override
  final url = Uri.parse('http://127.0.0.1:12345/mcp');
  @override
  final token = 'do-not-render';
  bool closed = false;
  @override
  Future<void> close() async {
    closed = true;
  }
}

void main() {
  for (final locale in [const Locale('en'), const Locale('ar')]) {
    testWidgets('MCP consent, failure, retry and revoke in $locale', (
      tester,
    ) async {
      Future<void> press(String label) async {
        final target = find.text(label);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      final store = ArtworkStore();
      final editor = EditorCubit(store);
      final endpoint = _Endpoint();
      var attempts = 0;
      final connection = ConnectionCubit(editor, (_) async {
        if (++attempts == 1) throw StateError('bind');
        return endpoint;
      });
      try {
        await tester.binding.setSurfaceSize(const Size(360, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final strings = lookupAppLocalizations(locale);
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showEditorConnection(context, connection),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(attempts, 0);
        expect(find.text(strings.mcpVisualStart), findsNothing);
        await press(strings.mcpAdvanced);
        await press(strings.mcpVisualStart);
        await press(strings.mcpStart);
        expect(attempts, 1);
        expect(connection.state, ConnectionPhase.failed);
        expect(find.text(strings.mcpFailed), findsOneWidget);
        await press(strings.mcpStart);
        expect(find.text(strings.mcpRunning), findsOneWidget);
        expect(connection.visual, false);
        expect(find.textContaining(endpoint.token), findsNothing);
        expect(find.text(endpoint.url.toString()), findsNothing);
        expect(find.text(strings.mcpTerminal), findsNothing);
        expect(find.text(strings.mcpCopyToken), findsNothing);
        expect(find.text(strings.mcpDesktop), findsOneWidget);
        endpoint.events.add(null);
        await tester.pumpAndSettle();
        expect(find.text(strings.mcpVerified), findsOneWidget);
        await press(strings.mcpStop);
        expect(endpoint.closed, true);
        expect(connection.visual, false);
        await press(strings.mcpCursor);
        await press(strings.mcpClaude);
        await press(strings.mcpFull);
        await press(strings.mcpAsk);
        expect(attempts, 2);
        expect(connection.endpoint, isNull);
        expect(find.text(strings.mcpWriteWarning), findsOneWidget);
        await tester.binding.setSurfaceSize(const Size(960, 680));
        await tester.pumpAndSettle();
        expect(find.text(connection.projectTitle), findsOneWidget);
        expect(find.text(strings.mcpProject), findsOneWidget);
        await press(strings.mcpStart);
        expect(connection.visual, true);
        expect(connection.client, DesktopClient.claude);
        expect(connection.access, EditAccess.ask);
        expect(find.text(strings.mcpClaude), findsOneWidget);
        expect(find.text(strings.mcpOnline), findsOneWidget);
        await tester.tap(find.byTooltip(strings.close));
        await tester.pumpAndSettle();
        expect(connection.visual, true);
        expect(connection.client, DesktopClient.claude);
        expect(connection.access, EditAccess.ask);
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text(strings.mcpClaude), findsOneWidget);
        expect(find.text(strings.mcpVisualStart), findsOneWidget);
        expect(find.text(strings.mcpDesktop), findsOneWidget);
        await press(strings.mcpStop);
        expect(find.text(strings.mcpStart), findsOneWidget);
        await press(strings.mcpStart);
        expect(connection.visual, true);
        expect(connection.access, EditAccess.readOnly);
        await press(strings.mcpStop);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await connection.close();
        await endpoint.events.close();
        await editor.close();
        store.dispose();
      }
    });
  }
}
