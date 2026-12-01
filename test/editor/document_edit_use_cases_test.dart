import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/connection_clearance.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/features/editor/application/use_cases/commit_document_edit.dart';
import 'package:mbsketch/features/editor/application/use_cases/prepare_document_edit.dart';
import 'package:mbsketch/features/editor/application/use_cases/read_editor_context.dart';
import 'package:mbsketch/features/editor/domain/editor_context.dart';
import 'package:mbsketch/features/editor/domain/prepared_document_edit.dart';

const squareSvg =
    '<svg width="20" height="20"><rect width="20" height="20" fill="red"/></svg>';

class ControlledArtworkStore extends ArtworkStore {
  String? blockedId;
  final entered = Completer<void>();
  final release = Completer<void>();
  int loads = 0;

  @override
  Future<Artwork> load(Graphic graphic) async {
    loads++;
    if (graphic.id == blockedId && !release.isCompleted) {
      if (!entered.isCompleted) entered.complete();
      await release.future;
    }
    return super.load(graphic);
  }
}

Future<void> settled(EditorCubit editor) async {
  if (editor.state.busy) {
    await editor.stream.firstWhere((state) => !state.busy);
  }
  expect(editor.state.error, isNull);
}

DoodleProject withSquare(DoodleProject source) => source.copyWith(
  scenes: [
    source.scenes.first.copyWith(
      graphics: [Graphic(id: 'square', svg: squareSvg)],
    ),
    ...source.scenes.skip(1),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ControlledArtworkStore artwork;
  late EditorCubit editor;

  setUp(() async {
    artwork = ControlledArtworkStore();
    editor = EditorCubit(
      artwork,
      project: DoodleProject(
        scenes: [
          Scene(
            id: 'first',
            graphics: [Graphic(id: 'selected', svg: squareSvg)],
          ),
          Scene(id: 'second'),
        ],
      ),
    );
    await editor.rebuild();
    artwork.loads = 0;
  });

  tearDown(() async {
    if (!artwork.release.isCompleted) artwork.release.complete();
    await editor.close();
    await artwork.dispose();
  });

  test(
    'context scopes distinguish selection, scene, reload and document edits',
    () async {
      final read = ReadEditorContext(editor);
      final source = read();
      expect(() => source.selection.add('unexpected'), throwsUnsupportedError);

      editor.selectGraphics({'selected'});
      expect(read.isCurrent(source), isTrue);
      expect(read.isCurrent(source, scope: DocumentEditScope.scene), isTrue);
      expect(
        read.isCurrent(source, scope: DocumentEditScope.selection),
        isFalse,
      );

      editor.selectScene(1);
      expect(read.isCurrent(source), isTrue);
      expect(read.isCurrent(source, scope: DocumentEditScope.scene), isFalse);

      editor.load(source.project);
      await settled(editor);
      expect(identical(editor.state.project, source.project), isTrue);
      expect(read.isCurrent(source), isFalse);
    },
  );

  test('preparation is uncommitted; commit is one Undo step with no extra planning', () async {
    final source = ReadEditorContext(editor)();
    final proposal = await PrepareDocumentEdit(editor)(
      source: source,
      candidate: withSquare(source.project),
      isCurrent: () => true,
    );
    expect(proposal, isNotNull);
    expect(editor.state.project, same(source.project));
    expect(editor.canUndo, isFalse);
    expect(proposal!.plan!.project, same(proposal.project));
    expect(artwork.loads, 1);

    final commit = CommitDocumentEdit(editor);
    expect(commit(proposal, isCurrent: () => true), isTrue);
    await settled(editor);
    expect(editor.state.project, same(proposal.project));
    expect(artwork.loads, 2);
    expect(commit(proposal, isCurrent: () => true), isFalse);

    editor.undo();
    await settled(editor);
    expect(editor.state.project, same(source.project));
    expect(editor.canUndo, isFalse);
    editor.redo();
    await settled(editor);
    expect(editor.state.project, same(proposal.project));
  });

  test(
    'a no-op does not plan, add history or change the active scene',
    () async {
      final source = ReadEditorContext(editor)();
      final proposal = await PrepareDocumentEdit(editor)(
        source: source,
        candidate: source.project,
        sceneIndex: 1,
        isCurrent: () => true,
      );
      expect(proposal!.isNoOp, isTrue);
      expect(
        CommitDocumentEdit(editor)(proposal, isCurrent: () => true),
        isTrue,
      );
      expect(editor.state.project, same(source.project));
      expect(editor.state.sceneIndex, 0);
      expect(editor.canUndo, isFalse);
      expect(artwork.loads, 0);
    },
  );

  test(
    'an intervening edit and Undo cannot make an old proposal current again',
    () async {
      final source = ReadEditorContext(editor)();
      final proposal = (await PrepareDocumentEdit(editor)(
        source: source,
        candidate: withSquare(source.project),
        isCurrent: () => true,
      ))!;
      editor.change(source.project.copyWith(title: 'Manual edit'));
      await settled(editor);
      expect(
        CommitDocumentEdit(editor)(proposal, isCurrent: () => true),
        isFalse,
      );
      editor.undo();
      await settled(editor);
      expect(editor.state.project, same(source.project));
      expect(
        CommitDocumentEdit(editor)(proposal, isCurrent: () => true),
        isFalse,
      );
      expect(editor.canUndo, isFalse);
    },
  );

  test(
    'cancelled preparation discards its proposal and borrows shared artwork',
    () async {
      final source = ReadEditorContext(editor)();
      artwork.blockedId = 'square';
      var active = true;
      final pending = PrepareDocumentEdit(editor)(
        source: source,
        candidate: withSquare(source.project),
        isCurrent: () => active,
      );
      await artwork.entered.future;
      active = false;
      artwork.release.complete();
      expect(await pending, isNull);
      expect(editor.state.project, same(source.project));
      expect(editor.canUndo, isFalse);
      expect(artwork.isDisposed, isFalse);
      expect(
        await artwork.load(Graphic(id: 'square', svg: squareSvg)),
        isA<Artwork>(),
      );
    },
  );

  test(
    'preparation evaluates the host scope policy after asynchronous work',
    () async {
      final read = ReadEditorContext(editor);
      final source = read();
      var scope = DocumentEditScope.selection;
      artwork.blockedId = 'square';
      final pending = PrepareDocumentEdit(editor)(
        source: source,
        candidate: withSquare(source.project),
        isCurrent: () => read.isCurrent(source, scope: scope),
      );
      await artwork.entered.future;
      editor.selectGraphics({'selected'});
      scope = DocumentEditScope.project;
      artwork.release.complete();
      final proposal = await pending;
      expect(proposal, isNotNull);
      expect(
        CommitDocumentEdit(editor)(
          proposal!,
          isCurrent: () => read.isCurrent(source, scope: scope),
        ),
        isTrue,
      );
      await settled(editor);
    },
  );

  test('a proposal rejects an unrelated prepared plan', () async {
    final source = ReadEditorContext(editor)();
    final proposal = (await PrepareDocumentEdit(editor)(
      source: source,
      candidate: withSquare(source.project),
      isCurrent: () => true,
    ))!;
    expect(
      () => PreparedDocumentEdit(
        source: source,
        project: source.project.copyWith(title: 'Other candidate'),
        plan: proposal.plan,
      ),
      throwsArgumentError,
    );
  });

  test('owner-rejected routing reports failure without changing document or history', () {
    final source = ReadEditorContext(editor)();
    final candidate = source.project.copyWith(
      scenes: [
        source.project.scenes.first.copyWith(
          graphics: [
            Graphic(
              id: 'unsafe',
              svg: squareSvg,
              sourceJson: const {
                'FlutterConnection': {
                  'routing': clearanceConnectionRouting,
                  'routeValid': false,
                },
              },
            ),
          ],
        ),
      ],
    );
    final proposal = PreparedDocumentEdit(
      source: source,
      project: candidate,
      plan: ProjectPlan(candidate, const [], 0),
    );
    expect(
      CommitDocumentEdit(editor)(proposal, isCurrent: () => true),
      isFalse,
    );
    expect(editor.state.project, same(source.project));
    expect(editor.state.revision, source.revision);
    expect(editor.state.error, connectionRoutingFailureMessage);
    expect(editor.canUndo, isFalse);
  });

  test(
    'invalid target scene indices cannot prepare or commit a candidate',
    () async {
      final source = ReadEditorContext(editor)();
      final candidate = withSquare(source.project);
      for (final index in [-1, candidate.scenes.length]) {
        expect(
          await PrepareDocumentEdit(editor)(
            source: source,
            candidate: candidate,
            sceneIndex: index,
            isCurrent: () => true,
          ),
          isNull,
        );
        final proposal = PreparedDocumentEdit(
          source: source,
          project: candidate,
          plan: ProjectPlan(candidate, const [], 0),
          sceneIndex: index,
        );
        expect(
          CommitDocumentEdit(editor)(proposal, isCurrent: () => true),
          isFalse,
        );
      }
      expect(artwork.loads, 0);
      expect(editor.state.project, same(source.project));
      expect(editor.state.sceneIndex, 0);
      expect(editor.canUndo, isFalse);
    },
  );
  test(
    'implicit active-scene indices and empty candidates are validated',
    () async {
      editor.selectScene(1);
      final source = ReadEditorContext(editor)();
      for (final scenes in [
        <Scene>[],
        [source.project.scenes.first],
      ]) {
        final candidate = source.project.copyWith(scenes: scenes);
        expect(
          await PrepareDocumentEdit(editor)(
            source: source,
            candidate: candidate,
            isCurrent: () => true,
          ),
          isNull,
        );
        final proposal = PreparedDocumentEdit(
          source: source,
          project: candidate,
          plan: ProjectPlan(candidate, const [], 0),
        );
        expect(
          CommitDocumentEdit(editor)(proposal, isCurrent: () => true),
          isFalse,
        );
      }
      expect(editor.state.project, same(source.project));
      expect(editor.state.sceneIndex, 1);
      expect(editor.canUndo, isFalse);
      expect(artwork.loads, 0);
    },
  );
}
