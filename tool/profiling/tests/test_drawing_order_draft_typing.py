"""Execute the exact generated QA oracle with real document/draft/plan types.

This headless smoke test is not a performance or native-window measurement.
"""
import ast
import hashlib
import importlib.util
from pathlib import Path
import subprocess
import unittest
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[3]
PREPARER = ROOT / 'tool/profiling/prepare_drawing_order.py'

HEADER = r'''
import 'dart:developer' as dev;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import 'package:mbsketch/features/drawing_order/presentation/order_editor/drawing_order_preview.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
class Frames {
  Frames(double budget);
  int count = 1;
  int? endUs;
  void add(dynamic timings) {}
  Map<String,Object?> json() => {};
}
final emitted = <String>[];
void emit(String phase, Map<String,Object?> values) {emitted.add(phase);}
Future<void> pumpUntil(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 100 && !ready(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
    await tester.pump();
  }
  expect(ready(),isTrue);
}
class BorrowedWindow {
  BorrowedWindow(this.editor, this.tester): drawingOrder = DrawingOrderCubit(editor);
  final EditorCubit editor;
  final WidgetTester tester;
  final DrawingOrderCubit drawingOrder;
  bool preview = false;
  ProjectPlan? previewPlan;
  void beginDrawingOrder(DrawingOrderScope scope) => drawingOrder.begin(scope);
  Future<void> previewDrawingOrder() async {
    previewPlan = await tester.runAsync<ProjectPlan?>(() => buildDrawingOrderPreview(editor, drawingOrder));
    preview = previewPlan != null;
  }
  void stop() {preview = false; previewPlan = null;}
  void cancelDrawingOrder() => drawingOrder.cancel();
  void applyDrawingOrder() {
    final request = drawingOrder.state;
    final result = editor.applyDrawingOrder(sceneId:request.sceneId!, documentEpoch:request.documentEpoch!,sourceOrder:request.sourceIds,resultOrder:request.resultIds);
    expect(result, DrawingOrderCommitResult.applied);
    drawingOrder.cancel();
  }
}
'''

class DraftTyping(unittest.TestCase):
    def test_common_generation_byte_identity(self):
        fixed = PREPARER.read_text()
        old = subprocess.check_output(['git', 'show', 'HEAD:tool/profiling/prepare_drawing_order.py'], cwd=ROOT,text=True)
        template = (ROOT/'tool/profiling/drawing_order.dart.template').read_text()
        values = dict(template=template,args=SimpleNamespace(draft=False),start_route='route',start_nonce='nonce',bundle_id='private.qa',container=Path('/private/container'),commit='frozen',json=__import__('json'))
        def generated(source):
            tree = ast.parse(source)
            expression = next(n.args[0] for n in ast.walk(tree) if isinstance(n,ast.Call) and isinstance(n.func,ast.Attribute) and n.func.attr == 'write_text' and n.args and 'template.replace' in ast.unparse(n.args[0]))
            return eval(compile(ast.Expression(expression),str(PREPARER),'eval'),values)
        before, after = generated(old), generated(fixed)
        self.assertEqual(before, after)
        self.assertNotIn("engine/timeline.dart",after)
        print('Common generated main byte-identical: SHA256 '+hashlib.sha256(after.encode()).hexdigest())

    def test_exact_oracle_old_failure_and_typed_success(self):
        spec = importlib.util.spec_from_file_location('prepare', PREPARER)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        fixed = module.DRAFT_BODY
        old = fixed.replace('final List<Graphic> graphics', 'final graphics').replace('final DrawingOrderState request', 'final request').replace('final ProjectPlan previewPlan', 'final previewPlan')
        self.assertNotEqual(old, fixed)
        dart = HEADER + '\nFuture<void> oldOracle(WidgetTester tester, dynamic window, int cycle, double budget, String load) async {' + old + '\n}\nFuture<void> fixedOracle(WidgetTester tester, dynamic window, int cycle, double budget, String load) async {' + fixed + r'''
}
void main() {
  for (final old in [true,false]) {
    testWidgets(old ? 'prior exact draft oracle fails typed where callback' : 'typed exact draft oracle passes all group and preview assertions', (tester) async {
      emitted.clear();
      final art = ArtworkStore();
      final editor = EditorCubit(art, project: DoodleProject(scenes:[Scene(id:'qa-scene',graphics:[
        Graphic(id:'a',groupId:'qa-group',svg:'<svg width="10" height="10"><rect width="10" height="10" fill="red"/></svg>'),
        Graphic(id:'b',groupId:'qa-group',svg:'<svg width="10" height="10"><rect width="10" height="10" fill="blue"/></svg>'),
        Graphic(id:'hidden',visible:false),
        Graphic(id:'c',svg:'<svg width="10" height="10"><rect width="10" height="10" fill="green"/></svg>'),
      ])]));
      final window = BorrowedWindow(editor,tester);
      try {
        await tester.runAsync(editor.rebuild);
        if (old) {
          await expectLater(oldOracle(tester,window,0,8.333,'small'),throwsA(isA<TypeError>()));
          expect(emitted,isEmpty);
        } else {
          await fixedOracle(tester,window,0,8.333,'small');
          expect(emitted,['draft']);
          expect(editor.state.scene.graphics.map((g)=>g.id),['a','b','hidden','c']);
          expect(editor.canRedo,isTrue);
        }
      } finally {
        await window.drawingOrder.close();
        await tester.runAsync(editor.close);
        await tester.runAsync(art.dispose);
      }
    });
  }
}
'''
        path = ROOT / 'test' / 'qa_generated_draft_typing_smoke_test.dart'
        self.assertFalse(path.exists(), 'Do not overwrite another test')
        try:
            path.write_text(dart)
            result = subprocess.run(['flutter','test','--no-pub','--reporter=json',str(path)],cwd=ROOT,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=60)
            proof = ROOT/'artifacts/review/drawing-order/qa-draft-typing-proof'
            proof.mkdir(parents=True,exist_ok=True)
            (proof/'old-fixed-json.log').write_text(result.stdout)
            rows = [__import__('json').loads(line) for line in result.stdout.splitlines() if line.startswith('{')]
            names = {r['test']['id']:r['test']['name'] for r in rows if r['type']=='testStart'}
            done = {names[r['testID']]:r['result'] for r in rows if r['type']=='testDone' and r['testID'] in names}
            # The old-body test intentionally records a framework error while the
            # unchanged fixed-body test must independently finish successfully.
            self.assertNotEqual(result.returncode,0,result.stdout)
            self.assertIn("not a subtype of type '(String) => bool'",result.stdout)
            self.assertEqual(done['prior exact draft oracle fails typed where callback'],'error',result.stdout)
            self.assertEqual(done['typed exact draft oracle passes all group and preview assertions'],'success',result.stdout)
        except subprocess.TimeoutExpired as error:
            proof = ROOT/'artifacts/review/drawing-order/qa-draft-typing-proof'
            proof.mkdir(parents=True,exist_ok=True)
            output = error.stdout or ''
            (proof/'timeout.log').write_text(output.decode() if isinstance(output,bytes) else output)
            raise
        finally:
            path.unlink(missing_ok=True)

if __name__ == '__main__':
    unittest.main()
