import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/audio_playback.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/output_variants/presentation/output_editor/output_draft_cubit.dart';
import 'package:mbsketch/features/output_variants/presentation/output_editor/output_preparation_session.dart';

import 'script_studio_test.dart' show FakeStudioAi;

class SessionAi extends FakeStudioAi {
  SessionAi(this.events);
  final List<String> events;
  @override
  Future<void> close() async {
    events.add('ai');
    await super.close();
  }
}

class SessionAudio extends AudioPlayback {
  SessionAudio(this.events);
  final List<String> events;
  @override
  Future<void> dispose() async {
    events.add('audio');
  }
}

class SessionDraft extends OutputDraftCubit {
  SessionDraft(
    DoodleProject source,
    SessionAi ai,
    this.events, {
    this.failClose = false,
  }) : super(source: source, ai: ai, snapshot: (_) async => Uint8List(0));
  final List<String> events;
  final bool failClose;
  @override
  Future<void> close() async {
    events.add('draft');
    await super.close();
    if (failClose) throw StateError('draft cleanup');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final stage in ['audio', 'draft', 'preview']) {
    test(
      'failed $stage setup releases every previously acquired owner',
      () async {
        final events = <String>[];
        final art = ArtworkStore();
        addTearDown(art.dispose);
        final source = DoodleProject();
        final ai = SessionAi(events);
        final session = OutputPreparationSession(ai);
        expect(
          () => session.initialize(
            source,
            art,
            createAudio: () {
              if (stage == 'audio') throw StateError('audio setup');
              return SessionAudio(events);
            },
            createDraft: (_) {
              if (stage == 'draft') throw StateError('draft setup');
              return SessionDraft(source, ai, events);
            },
            createPreview: (_) => throw StateError('preview setup'),
          ),
          throwsStateError,
        );
        await session.close();
        expect(events, switch (stage) {
          'audio' => ['ai'],
          'draft' => ['audio', 'ai'],
          _ => ['draft', 'audio', 'ai'],
        });
        await session.close();
        expect(events.where((event) => event == 'ai'), hasLength(1));
        expect(ai.accountEvents.isClosed, true);
      },
    );
  }
  test('a failed draft cleanup still releases audio and AI, once', () async {
    final events = <String>[];
    final art = ArtworkStore();
    addTearDown(art.dispose);
    final source = DoodleProject();
    final ai = SessionAi(events);
    final session = OutputPreparationSession(ai);
    session.initialize(
      source,
      art,
      createAudio: () => SessionAudio(events),
      createDraft: (_) => SessionDraft(source, ai, events, failClose: true),
    );
    await expectLater(session.close(), throwsStateError);
    expect(events, ['draft', 'audio', 'ai']);
    expect(session.preview.isClosed, true);
    expect(session.draft.isClosed, true);
    expect(ai.accountEvents.isClosed, true);
    await expectLater(session.close(), throwsStateError);
    expect(events, ['draft', 'audio', 'ai']);
  });
  test(
    'entry discarded before initialization closes only acquired AI',
    () async {
      final events = <String>[];
      final ai = SessionAi(events);
      final session = OutputPreparationSession(ai);
      await session.close();
      expect(events, ['ai']);
      expect(ai.accountEvents.isClosed, true);
    },
  );
}
