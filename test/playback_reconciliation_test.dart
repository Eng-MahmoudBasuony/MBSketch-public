import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/editor/domain/playback_reconciliation.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/timeline_view/domain/sessions/playback_scope_cubit.dart';

void main() {
  test(
    'stops before resolving changed selection, preserving live scope policy',
    () async {
      final art = ArtworkStore(),
          scope = PlaybackScopeCubit(),
          drawing = DrawingCubit();
      addTearDown(art.dispose);
      addTearDown(scope.close);
      addTearDown(drawing.close);
      final project = DoodleProject(
        id: 'qa',
        scenes: [
          Scene(
            id: 'scene',
            graphics: [
              for (final id in ['a', 'b'])
                Graphic(
                  id: id,
                  duration: 2,
                  svg: '<svg width="100" height="100"><path d="M0 0L100 100"/></svg>',
                ),
            ],
          ),
        ],
      );
      final plan = await ProjectPlan.build(project, art);
      var state = EditorState(project: project, plan: plan, selection: {'a'});
      final calls = <bool>[];
      final operation = PlaybackReconciliation(state, scope, drawing, ({
        required bool resetTime,
      }) {
        expect(scope.state.ids, {'a'}); // Stop precedes choose/reconcile.
        expect(drawing.state.moveOnly, true); // Cancellation follows scope.
        calls.add(resetTime);
      });
      scope.choose(PlaybackScope.selection, 'scene', {'a'});
      scope.setLoop(true);
      scope.adjust(scope.withMargins(.2, .3));
      drawing.choose(DrawingTool.select, moveOnly: true);
      state = state.copyWith(selection: {'b'});
      operation.reconcile(state, preview: true, rangeRevision: 0);
      expect(calls, [false]);
      expect(scope.state.ids, {'b'});
      expect(scope.state.loop, true);
      expect(scope.state.before, .2);
      expect(scope.state.after, .3);
      expect(drawing.state.moveOnly, false);
      operation.reconcile(state, preview: false, rangeRevision: null);
      expect(calls, [false]); // Repeated emission is not another stop.
      expect(project.encode(), plan.project.encode());
    },
  );

  test(
    'project preview permits selection; revision and project identity differ',
    () {
      final scope = PlaybackScopeCubit(), drawing = DrawingCubit();
      addTearDown(scope.close);
      addTearDown(drawing.close);
      final project = DoodleProject(
        id: 'first',
        scenes: [Scene(id: 'scene')],
      );
      var state = EditorState(project: project, selection: {'a'}, revision: 4);
      final stops = <bool>[];
      final operation = PlaybackReconciliation(
        state,
        scope,
        drawing,
        ({required bool resetTime}) => stops.add(resetTime),
      );
      drawing.choose(DrawingTool.select, moveOnly: true);
      operation.reconcile(state, preview: true, rangeRevision: 4);
      expect(drawing.state.moveOnly, true);
      state = state.copyWith(selection: {'b'});
      operation.reconcile(state, preview: true, rangeRevision: 4);
      expect(stops, isEmpty);
      expect(drawing.state.moveOnly, false);
      state = state.copyWith(revision: 5);
      operation.reconcile(state, preview: true, rangeRevision: 4);
      expect(stops, [false]);
      state = state.copyWith(
        project: DoodleProject(id: 'second', scenes: project.scenes),
      );
      operation.reconcile(state, preview: true, rangeRevision: 5);
      expect(stops, [false, true]);
      expect(scope.isClosed, false);
      expect(drawing.isClosed, false); // Borrowed Cubits are never closed here.
    },
  );
}
