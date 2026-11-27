import 'dart:async';
import 'dart:ui';

import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/engine/artwork.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/infrastructure/studio_ai.dart';
import 'package:mbsketch/features/script_studio/infrastructure/studio_preferences.dart';

import 'script_studio_test.dart';

class MemoryChoices implements StudioPreferences {
  Map<String, String> values = {};
  @override
  Future<Map<String, String>> read() async => Map.of(values);
  @override
  Future<void> write(Map<String, String> choices) async {
    values = Map.of(choices);
  }
}

class AccountAi extends FakeStudioAi {
  final events = StreamController<bool>.broadcast();
  bool signedIn = false;
  StudioConnection? catalog;
  Completer<StudioConnection>? delayed;
  @override
  Stream<bool> get accountChanges => events.stream;
  @override
  Future<StudioConnection> connect() async =>
      delayed?.future ??
      (signedIn ? catalog ?? await super.connect() : const StudioConnection());
  @override
  Future<void> logout() async {
    signedIn = false;
    events.add(true);
  }

  @override
  Future<void> close() async {
    await events.close();
    await super.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('production preferences survive a new store instance', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await PreferencesStudioStore().write({
      'model': 'test',
      'effort:test': 'high',
    });
    expect(await PreferencesStudioStore().read(), {
      'model': 'test',
      'effort:test': 'high',
    });
  });
  test('browser notification restores account automatically, preferences survive reopen and logout keeps draft', () async {
    final store = MemoryChoices();
    final repo = MemoryStudioRepository();
    final art = ArtworkStore();
    addTearDown(art.dispose);
    StudioCubit create(AccountAi ai) => StudioCubit(
      repository: repo,
      ai: ai,
      preferences: store,
      projectId: 'p',
      size: const Size(960, 540),
      artworks: art,
    );
    final ai = AccountAi();
    final c = create(ai);
    await c.load();
    expect(c.state.connection.signedIn, false);
    await c.saveInput('preserve my script', '');
    await c.login();
    expect(c.state.loginPending, true);
    ai.signedIn = true;
    ai.events.add(true);
    await Future<void>.delayed(Duration.zero);
    expect(c.state.connection.email, 'artist@example.com');
    expect(c.state.loginPending, false);
    expect(c.state.effort, 'low');
    c.selectModel('test-model');
    c.selectEffort('high');
    c.selectEffort('unsupported');
    expect(c.state.effort, 'high');
    await c.close();
    final nextAi = AccountAi()..signedIn = true;
    final next = create(nextAi);
    await next.load();
    expect(next.state.effort, 'high');
    expect(next.state.model, 'test-model');
    final pending = Completer<StudioConnection>();
    nextAi.delayed = pending;
    final refresh = next.connect();
    await next.logout();
    pending.complete(await FakeStudioAi().connect());
    await refresh;
    await Future<void>.delayed(Duration.zero);
    expect(next.state.connection.signedIn, false);
    expect(next.state.document.inputScript, 'preserve my script');
    await next.close();
  });
  test('each model restores its own supported effort', () async {
    final ai = AccountAi()
      ..signedIn = true
      ..catalog = const StudioConnection(
        signedIn: true,
        models: ['fast', 'deep'],
        model: 'fast',
        efforts: {
          'fast': ['low'],
          'deep': ['medium', 'high'],
        },
        defaultEfforts: {'fast': 'low', 'deep': 'medium'},
      );
    final art = ArtworkStore();
    final c = StudioCubit(
      repository: MemoryStudioRepository(),
      ai: ai,
      preferences: MemoryChoices(),
      projectId: 'p',
      size: const Size(960, 540),
      artworks: art,
    );
    await c.load();
    expect(c.state.effort, 'low');
    c.selectModel('deep');
    expect(c.state.effort, 'medium');
    c.selectEffort('high');
    c.selectModel('fast');
    expect(c.state.effort, 'low');
    c.selectModel('deep');
    expect(c.state.effort, 'high');
    await c.close();
    await art.dispose();
  });
  test('failed login clears pending and unavailable saved preferences use supported defaults', () async {
    final ai = AccountAi();
    final art = ArtworkStore();
    final store = MemoryChoices()
      ..values = {'model': 'removed', 'effort:test-model': 'unsupported'};
    final c = StudioCubit(
      repository: MemoryStudioRepository(),
      ai: ai,
      preferences: store,
      projectId: 'p',
      size: const Size(960, 540),
      artworks: art,
    );
    await c.load();
    await c.login();
    ai.events.add(false);
    await Future<void>.delayed(Duration.zero);
    expect(c.state.loginPending, false);
    expect(c.state.message, 'Sign-in failed. Please try again.');
    ai.signedIn = true;
    await c.connect();
    expect(c.state.model, 'test-model');
    expect(c.state.effort, 'low');
    await c.close();
    await art.dispose();
  });
}
