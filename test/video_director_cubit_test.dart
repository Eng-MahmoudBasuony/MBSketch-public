import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';
import 'package:mbsketch/features/video_director/domain/contracts/director_tools.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';
import 'package:mbsketch/features/video_director/domain/director_session.dart';
import 'package:mbsketch/features/video_director/domain/director_review_budget.dart';
import 'package:mbsketch/features/video_director/data/director_repository.dart';
import 'package:mbsketch/l10n/generated/app_localizations.dart';
import 'package:mbsketch/l10n/generated/legacy_message_adapter.dart';

import 'script_studio_test.dart' show FakeStudioAi;

import 'package:mbsketch/core/document/domain/connection_clearance.dart';

Map<String, dynamic> answer(
  String action, {
  Map<String, dynamic> args = const {},
  String reply = 'Ready',
}) => {'reply': reply, 'action': action, 'arguments': jsonEncode(args)};

class Sessions implements DirectorRepository {
  DirectorSession? session;
  bool fail = false;
  @override
  Future<DirectorSession?> read(String id) async => session;
  @override
  Future<void> write(DirectorSession next) async {
    if (fail) throw StateError('disk');
    session = DirectorSession.fromJson(jsonDecode(jsonEncode(next.toJson())));
  }
}

class DelayedSessions extends Sessions {
  final writing = Completer<void>();
  final resume = Completer<void>();
  @override
  Future<void> write(DirectorSession next) async {
    if (!writing.isCompleted) writing.complete();
    await resume.future;
    await super.write(next);
  }
}

class TimeoutSessions extends Sessions {
  @override
  Future<void> write(DirectorSession next) async {
    if (this.fail) throw TimeoutException('disk write');
    await super.write(next);
  }
}

class Tools implements DirectorTools {
  int version = 0, calls = 0, cancelled = 0;
  Completer<void>? pending;
  final actions = <String>[];
  @override
  Map<String, dynamic> context() => {'version': version};
  @override
  Object captureVersion() => version;
  @override
  bool isCurrent(Object value) => value == version;
  @override
  Future<DirectorToolResult> execute(
    DirectorCommand command,
    Object value,
    bool Function() active,
    void Function(String) progress,
  ) async {
    await pending?.future;
    if (!active() || !isCurrent(value)) {
      return const DirectorToolResult({'ok': false});
    }
    calls++;
    actions.add(command.action);
    if (command.action == 'inspect_frame') {
      return DirectorToolResult({
        'ok': true,
      }, image: Uint8List.fromList([1, 2]));
    }
    version++;
    return const DirectorToolResult({'ok': true});
  }

  @override
  Future<void> cancel() async {
    cancelled++;
  }
}

class SourceMaterialTools extends Tools implements DirectorSourceMaterialTools {
  String material = '';
  @override
  void setSourceMaterial(String value) => material = value;
}

class AutomaticTools extends Tools {
  @override
  Future<DirectorToolResult> execute(
    DirectorCommand command,
    Object value,
    bool Function() active,
    void Function(String) progress,
  ) async {
    final result = await super.execute(command, value, active, progress);
    return command.action == 'direct_video' && result.data['ok'] == true
        ? const DirectorToolResult({'ok': true, 'timelineRebuilt': true})
        : result;
  }
}

class FailedAutomaticTools extends Tools {
  FailedAutomaticTools([this.reason = 'artwork_review_unavailable']);
  final String reason;
  @override
  Future<DirectorToolResult> execute(
    DirectorCommand command,
    Object value,
    bool Function() active,
    void Function(String) progress,
  ) async {
    calls++;
    actions.add(command.action);
    return DirectorToolResult({'ok': false, 'reason': reason});
  }
}

class VisualAi extends FakeStudioAi implements VisualStudioAi {
  Uint8List? received;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async {
    received = image;
    return generate(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
    );
  }
}

void main() {
  test(
    'stop during user persistence prevents further source preparation',
    () async {
      final sessions = DelayedSessions();
      final host = SourceMaterialTools();
      final ai = FakeStudioAi();
      final director = DirectorCubit(
        projectId: 'stopped',
        ai: ai,
        tools: host,
        repository: sessions,
        model: () => 'test',
        effort: () => '',
      );
      addTearDown(() async {
        if (!sessions.resume.isCompleted) sessions.resume.complete();
        await director.close();
        await ai.close();
      });
      await director.load();
      final work = director.send('Make a board');
      await sessions.writing.future;
      await director.stop();
      sessions.resume.complete();
      await work;
      expect(sessions.session!.promptMessages.last.text, 'Make a board');
      expect(host.material, isEmpty);
      expect(ai.prompts, isEmpty);
      expect(director.state.busy, isFalse);
    },
  );
  test('failed automatic production retains its cause and ends without another model turn', () async {
    final ai = FakeStudioAi()..answers.add(answer('finish'));
    final host = FailedAutomaticTools();
    final director = DirectorCubit(
      projectId: 'failed-automatic',
      ai: ai,
      tools: host,
      repository: Sessions(),
      model: () => 'test',
      effort: () => '',
    );
    await director.load();
    await director.directFromAudio('Direct the audio', '');
    expect(host.actions, ['direct_video']);
    expect(ai.prompts, isEmpty);
    expect(director.state.busy, false);
    expect(director.state.stage, isEmpty);
    expect(director.state.error, directorAutomaticFailedMessage);
    expect(
      jsonEncode(director.state.session.toJson()),
      contains('artwork_review_unavailable'),
    );
    await director.send('Explain this failure');
    expect(ai.prompts, hasLength(1));
    expect(host.actions, ['direct_video']);
    expect(director.state.error, isEmpty);
    await director.close();
  });
  test('automatic routing failure exposes its localized cause without another inference or document change', () async {
    final ai = FakeStudioAi();
    final host = FailedAutomaticTools(connectionRoutingFailureMessage);
    final repository = Sessions();
    final director = DirectorCubit(
      projectId: 'routing-failure',
      ai: ai,
      tools: host,
      repository: repository,
      model: () => 'test',
      effort: () => '',
    );
    await director.load();
    await director.directFromAudio('Direct the audio', '');
    expect(director.state.error, directorConnectionRoutingRejected);
    final localizedCause = localizeLegacyMessage(
      lookupAppLocalizations(const Locale('ar')),
      directorConnectionRoutingRejected,
    );
    expect(localizedCause, contains('مسارات آمنة'));
    expect(localizedCause, contains('التعديلات اليدوية'));
    expect(director.state.busy, false);
    expect(ai.prompts, isEmpty);
    expect(host.actions, ['direct_video']);
    expect(host.version, 0);
    expect(
      jsonEncode(repository.session!.toJson()),
      contains(connectionRoutingFailureMessage),
    );
    await director.close();
  });
  test('source material contains human messages and excludes generated code fences', () async {
    final ai = FakeStudioAi()
      ..answers.addAll([
        answer('finish', reply: '```dart\nmodelOnly();\n```'),
        answer('finish'),
      ]);
    final host = SourceMaterialTools();
    final director = DirectorCubit(
      projectId: 'source-material',
      ai: ai,
      tools: host,
      repository: Sessions(),
      model: () => 'test',
      effort: () => '',
    );
    await director.load();
    await director.send('Preserve this source: ```dart\nhumanOnly();\n```');
    await director.directFromAudio('Build from audio', 'Keep source');
    expect(host.material, contains('humanOnly();'));
    expect(host.material, contains('Build from audio'));
    expect(host.material, isNot(contains('modelOnly();')));
    await director.close();
  });
  test('automatic attention cannot be bypassed by another zoom in the same turn, while explicit follow-up stays available', () async {
    final ai = FakeStudioAi()
      ..answers.addAll([
        answer('focus_scene'),
        answer('edit_scene', args: {'camera': {}}),
        answer('finish'),
      ]);
    final host = AutomaticTools();
    final director = DirectorCubit(
      projectId: 'automatic',
      ai: ai,
      tools: host,
      repository: Sessions(),
      model: () => 'test',
      effort: () => '',
    );
    await director.load();
    await director.directFromAudio('إخراج تلقائي', 'Preserve context');
    expect(host.actions, ['direct_video']);
    expect(
      jsonEncode(director.state.session.toJson()),
      contains('Automatic attention review is complete'),
    );
    ai.answers.addAll([answer('focus_scene'), answer('finish')]);
    await director.send('Review this specific camera focus again');
    expect(host.actions, ['direct_video', 'focus_scene']);
    await director.close();
  });
  test('automatic intent executes production before the model reviews without a confirmation loop', () async {
    final ai = FakeStudioAi()
      ..answers.add(answer('finish', reply: 'Review complete'));
    final tools = Tools(), repo = Sessions();
    final cubit = DirectorCubit(
      projectId: 'automatic',
      ai: ai,
      tools: tools,
      repository: repo,
      model: () => 'test',
      effort: () => '',
    );
    await cubit.load();
    await cubit.directFromAudio('إخراج تلقائي', 'Draw local folders');
    expect(cubit.state.intent, DirectorIntent.produce);
    expect(tools.actions, ['direct_video']);
    expect(
      ai.prompts.length,
      1,
      reason: 'The first model call reviews the tool result',
    );
    expect(
      jsonDecode(ai.prompts.single)['conversation'].last['text'],
      contains('direct_video'),
    );
    expect(cubit.state.busy, false);
    await cubit.directFromAudio('إخراج تلقائي', 'a' * 2001);
    expect(tools.calls, 1);
    expect(
      cubit.state.error,
      'Keep automatic visual direction within 2000 characters.',
    );
    await cubit.close();
  });
  test('discussion stays read-only, follow-up carries prior conversation and restores without replay', () async {
    final ai = FakeStudioAi()
      ..answers.addAll([
        answer('finish', reply: 'الخطة'),
        answer('finish', reply: 'تعديل الخطة'),
      ]);
    final tools = Tools(), repo = Sessions();
    final cubit = DirectorCubit(
      projectId: 'p',
      ai: ai,
      tools: tools,
      repository: repo,
      model: () => 'test',
      effort: () => 'low',
    );
    await cubit.load();
    await cubit.send('ناقش الفكرة');
    await cubit.send('خليها أبسط');
    expect(tools.calls, 0);
    expect(ai.prompts.last, contains('ناقش الفكرة'));
    expect(ai.prompts.last, contains('الخطة'));
    expect(cubit.state.session.messages.length, 4);
    await cubit.close();
    final reopened = DirectorCubit(
      projectId: 'p',
      ai: ai,
      tools: tools,
      repository: repo,
      model: () => 'test',
      effort: () => 'low',
    );
    await reopened.load();
    expect(reopened.state.session.messages.length, 4);
    expect(tools.calls, 0);
    await reopened.close();
    await ai.close();
  });
  test('production executes sequential tools and passes actual image to visual review', () async {
    final ai = VisualAi()
      ..answers.addAll([
        answer('create_video'),
        answer('inspect_frame', args: {'time': 1}),
        answer('finish'),
      ]);
    final tools = Tools(), repo = Sessions();
    final cubit = DirectorCubit(
      projectId: 'p',
      ai: ai,
      tools: tools,
      repository: repo,
      model: () => 'test',
      effort: () => 'low',
    );
    await cubit.load();
    cubit.setIntent(DirectorIntent.produce);
    await cubit.send('اصنع الفيديو');
    expect(tools.actions, ['create_video', 'inspect_frame']);
    expect(ai.received, [1, 2]);
    final prompt = jsonDecode(ai.prompts.last) as Map;
    final messages = prompt['conversation'] as List;
    final result = jsonDecode((messages.last as Map)['text'] as String) as Map;
    expect((result['result'] as Map)['ok'], isTrue);
    expect(cubit.state.busy, isFalse);
    expect(cubit.state.error, isEmpty);
    await cubit.close();
    await ai.close();
  });
  test(
    'intervening edit even before finish rejects a stale proposal',
    () async {
      final ai = FakeStudioAi()..pending = Completer();
      final tools = Tools();
      final cubit = DirectorCubit(
        projectId: 'p',
        ai: ai,
        tools: tools,
        repository: Sessions(),
        model: () => 'test',
        effort: () => 'low',
      );
      await cubit.load();
      final work = cubit.send('حرّك العنصر');
      await Future<void>.delayed(Duration.zero);
      tools.version++;
      ai.pending!.complete(answer('edit_scene'));
      await work;
      expect(tools.calls, 0);
      expect(cubit.state.error, contains('project changed'));
      await cubit.close();
      await ai.close();
    },
  );
  test(
    'stop rejects late tool work and prevents overlapping retries',
    () async {
      final ai = FakeStudioAi()..answers.add(answer('edit_scene'));
      final tools = Tools()..pending = Completer();
      final cubit = DirectorCubit(
        projectId: 'p',
        ai: ai,
        tools: tools,
        repository: Sessions(),
        model: () => 'test',
        effort: () => 'low',
      );
      await cubit.load();
      cubit.setIntent(DirectorIntent.produce);
      final work = cubit.send('عدّل');
      await Future<void>.delayed(Duration.zero);
      await cubit.stop();
      await cubit.send('طلب تاني');
      expect(ai.prompts.length, 1);
      expect(cubit.state.busy, isTrue);
      tools.pending!.complete();
      await work;
      expect(tools.calls, 0);
      expect(cubit.state.busy, isFalse);
      await cubit.close();
      await ai.close();
    },
  );
  test(
    'discussion mode rejects even a model-requested document mutation',
    () async {
      final ai = FakeStudioAi()
        ..answers.addAll([answer('edit_scene'), answer('finish')]);
      final tools = Tools();
      final cubit = DirectorCubit(
        projectId: 'p',
        ai: ai,
        tools: tools,
        repository: Sessions(),
        model: () => 'test',
        effort: () => 'low',
      );
      await cubit.load();
      await cubit.send('ناقش فقط');
      expect(tools.calls, 0);
      expect(ai.prompts.last, contains('discussion_mode_is_read_only'));
      await cubit.close();
      await ai.close();
    },
  );

  test(
    'failed persistence prevents mutations and subsequent retry works',
    () async {
      final ai = FakeStudioAi()..answers.add(answer('finish'));
      final tools = Tools(), repo = Sessions()..fail = true;
      final cubit = DirectorCubit(
        projectId: 'p',
        ai: ai,
        tools: tools,
        repository: repo,
        model: () => 'test',
        effort: () => 'low',
      );
      await cubit.load();
      await cubit.send('طلب');
      expect(ai.prompts, isEmpty);
      expect(tools.calls, 0);
      repo.fail = false;
      await cubit.send('حاول مجددًا');
      expect(cubit.state.error, isEmpty);
      expect(ai.prompts.length, 1);
      await cubit.close();
      await ai.close();
    },
  );

  test('repeated inspection stops locally and leaves busy clear rather than consuming all turns', () async {
    final ai = FakeStudioAi()
      ..answers.addAll([
        for (var i = 0; i < directorMaxReviewFrames + 1; i++)
          answer('inspect_frame', args: {'time': 1}),
      ]);
    final tools = Tools();
    final cubit = DirectorCubit(
      projectId: 'p',
      ai: ai,
      tools: tools,
      repository: Sessions(),
      model: () => 'test',
      effort: () => 'low',
    );
    await cubit.load();
    cubit.setIntent(DirectorIntent.produce);
    await cubit.send('Inspect the result');
    expect(tools.calls, directorMaxReviewFrames);
    expect(cubit.state.error, directorReviewLimitMessage);
    expect(cubit.state.busy, false);
    expect(jsonDecode(ai.prompts.last)['reviewBudget']['remainingFrames'], 0);
    ai.answers.add(answer('finish'));
    await cubit.send('Summarize');
    expect(cubit.state.error, isEmpty);
    await cubit.close();
    await ai.close();
  });

  test('repeated visual repairs are bounded; normal samples can finish successfully', () async {
    final ai = FakeStudioAi()
      ..answers.addAll([
        answer('create_video'),
        answer('inspect_frame', args: {'time': 1}),
        for (var i = 0; i < directorMaxReviewRepairs + 1; i++)
          answer('edit_scene'),
      ]);
    final tools = Tools();
    final cubit = DirectorCubit(
      projectId: 'p',
      ai: ai,
      tools: tools,
      repository: Sessions(),
      model: () => 'test',
      effort: () => 'low',
    );
    await cubit.load();
    cubit.setIntent(DirectorIntent.produce);
    await cubit.send('Create and review');
    expect(
      tools.actions.where((a) => a == 'edit_scene'),
      hasLength(directorMaxReviewRepairs),
    );
    expect(cubit.state.error, directorReviewLimitMessage);
    expect(cubit.state.busy, false);
    ai.answers.addAll([
      answer('inspect_frame', args: {'time': 1}),
      answer('inspect_frame', args: {'time': 2}),
      answer('inspect_frame', args: {'time': 3}),
      answer('finish'),
    ]);
    await cubit.send('Review early middle and final');
    expect(cubit.state.error, isEmpty);
    await cubit.close();
    await ai.close();
  });

  test('response timeout reports the cause and preserves completed work for follow-up', () async {
    final ai = FakeStudioAi()
      ..answers.addAll([answer('create_video'), answer('finish')]);
    final tools = Tools();
    final cubit = DirectorCubit(
      projectId: 'p',
      ai: ai,
      tools: tools,
      repository: Sessions(),
      model: () => 'test',
      effort: () => 'low',
    );
    await cubit.load();
    cubit.setIntent(DirectorIntent.produce);
    await cubit.send('Create');
    expect(tools.calls, 1);
    ai.pending = Completer();
    final request = cubit.send('Review');
    await Future<void>.delayed(Duration.zero);
    ai.pending!.completeError(TimeoutException('response'));
    await request;
    expect(cubit.state.error, contains('response timed out'));
    expect(cubit.state.busy, false);
    expect(tools.calls, 1);
    ai.pending = null;
    ai.answers.add(answer('finish'));
    await cubit.send('Summarize');
    expect(cubit.state.error, isEmpty);
    expect(tools.calls, 1);
    await cubit.close();
    await ai.close();
  });

  test(
    'timed-out conversation persistence does not poison a later retry',
    () async {
      final ai = FakeStudioAi()..answers.add(answer('finish'));
      final repo = TimeoutSessions()..fail = true;
      final tools = Tools();
      final cubit = DirectorCubit(
        projectId: 'p',
        ai: ai,
        tools: tools,
        repository: repo,
        model: () => 'test',
        effort: () => 'low',
      );
      await cubit.load();
      await cubit.send('First');
      expect(ai.prompts, isEmpty);
      repo.fail = false;
      await cubit.send('Retry');
      expect(cubit.state.error, isEmpty);
      expect(ai.prompts, hasLength(1));
      await cubit.close();
      await ai.close();
    },
  );
}
