import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/script_studio/application/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/data/studio_ai.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';
import 'package:mbsketch/features/video_director/application/director_artwork_revision.dart';
import 'package:mbsketch/features/video_director/application/project_director_tools.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_dialog.dart';
import 'package:mbsketch/core/media/audio_playback.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:mbsketch/core/platform/file_picker_memory.dart';

import '../test/scene_sync_cubit_test.dart' show FakeSpeech;
import '../test/script_studio_test.dart'
    show MemoryStudioRepository, drawingJson;
import '../test/video_director_cubit_test.dart' show Sessions, answer;
import '../test/video_director_reference_test.dart' show RevisionVisualAi;
import '../test/video_director_tools_test.dart' show settleEditor;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final live = const bool.fromEnvironment('DIRECTOR_LIVE_REVISION');
  final screenshotOnly = const bool.fromEnvironment('DIRECTOR_SCREENSHOT_ONLY');
  testWidgets(
    live ? 'live saved artwork revision uses target and style images' : 'native saved artwork revision retains editable elements and image roles',
    (tester) async {
      final output = await Directory.systemTemp.createTemp(
        'mbsketch-director-revision-',
      );
      final art = ArtworkStore(), audio = AudioPlayback();
      final project = live
          ? DoodleProject.decode(
              await File(
                const String.fromEnvironment('DIRECTOR_REVISION_PROJECT'),
              ).readAsString(),
            )
          : DoodleProject(
              settings: const ProjectSettings(
                showBrand: false,
                videoWidth: 640,
                videoHeight: 360,
              ),
              scenes: [
                Scene(
                  graphics: [
                    Graphic(
                      id: 'panel',
                      name: 'Solar panel',
                      svg: '<svg width="100" height="100"><path d="M10 15 L85 25 L70 80 L5 65 Z" stroke="#222222" fill="none"/></svg>',
                      x: 180,
                      y: 130,
                      width: 220,
                      height: 180,
                      duration: 2,
                    ),
                    Graphic(
                      id: 'title',
                      name: 'Title',
                      text: 'Solar الطاقة',
                      x: 50,
                      y: 30,
                      width: 400,
                      height: 65,
                      duration: 1,
                    ),
                  ],
                ),
              ],
            );
      final editor = EditorCubit(art, project: project);
      final ai = live ? await createStudioAi() : RevisionVisualAi();
      final studio = StudioCubit(
        repository: MemoryStudioRepository(),
        ai: ai,
        projectId: '${project.id}:revision-qa',
        size: project.settings.size,
        artworks: art,
      );
      final tools = ProjectDirectorTools(
        editor: editor,
        studio: studio,
        speech: FakeSpeech(),
        waveforms: WaveformRepository(),
        save: () async => true,
        export: () async {},
      );
      final repository = Sessions();
      final director = DirectorCubit(
        projectId: project.id,
        ai: ai,
        tools: tools,
        repository: repository,
        model: () => studio.state.model,
        effort: () => studio.state.effort,
      );
      try {
        await studio.load();
        if (studio.state.connecting) {
          await studio.stream.firstWhere((s) => !s.connecting);
        }
        expect(
          studio.state.connection.signedIn,
          true,
          reason: studio.state.message,
        );
        await director.load();
        await art.loadHands();
        final index = project.scenes.indexWhere(
          (s) => s.graphics.any((g) => g.name == 'Solar panel'),
        );
        expect(index, greaterThanOrEqualTo(0));
        editor.selectScene(index);
        await editor.rebuild();
        final panel = editor.state.scene.graphics.firstWhere(
          (g) => g.name == 'Solar panel',
        );
        final revision = DirectorArtworkRevision(ai, art);
        final target = await revision.snapshot(panel);
        final style = await revision.snapshot(
          Graphic(
            svg: '<svg width="100" height="100" viewBox="0 0 100 100"><path d="M12 58 C9 43 23 35 38 42 C44 17 73 18 81 43 C98 43 98 76 78 78 L25 78 C12 77 8 70 12 58 Z" stroke="#176B67" fill="#DFF0E8" stroke-width="2"/><path d="M20 67 L71 67 M28 58 L78 58" stroke="#176B67" fill="none" stroke-width="1.2"/></svg>',
          ),
        );
        await File('${output.path}/target.png').writeAsBytes(target);
        await File('${output.path}/style.png').writeAsBytes(style);
        await director.attachImage(
          DirectorImageRole.target,
          'target.png',
          target,
        );
        await director.attachImage(DirectorImageRole.style, 'style.png', style);
        expect(
          director.state.references.length,
          2,
          reason: director.state.error,
        );
        if (screenshotOnly) {
          editor.select(null);
          director.setEditScope(DirectorEditScope.request);
        } else {
          editor.selectGraphics({panel.id});
          director.setEditScope(DirectorEditScope.selection);
        }
        director.setIntent(DirectorIntent.produce);
        final source = editor.state.project;
        await File('${output.path}/before.png')
            .writeAsBytes(await tools.currentSceneImage());
        if (!live) {
          (ai as RevisionVisualAi).answers.addAll([
            answer(
              'revise_elements',
              args: {
                'sceneId': editor.state.scene.id,
                'ids': [panel.id],
                'instruction': 'Refine the solar panel with the style reference, preserve meaning.',
                'artworkMode': 'vector',
              },
            ),
            drawingJson(),
            answer('inspect_frame', args: {'time': 1}),
            answer('finish'),
          ]);
        }
        await director.send(
          screenshotOnly
              ? 'استخدم رسومات متجهة فقط مع شرح حدود الخامة. عدّل فقط العنصر الظاهر في صورة الهدف المرفقة؛ لم أحدد عنصرًا في المحرر ولن أذكر اسمه. تعرف عليه من الصورة ومقارنته بالمشهد الحالي، وحسّن تفاصيله بالخط الأخضر والتعبئة الخفيفة من مرجع الستايل، دون نسخ موضوع السحابة. حافظ على كل العناصر الأخرى ومواضعها ونصوصها وتوقيتها وصوتها، واستخدم revise_elements، ثم افحص فريمًا وسيطًا وآخر نهائيًا. لا تحفظ ولا تفتح التصدير.'
              : 'استخدم رسومات متجهة فقط مع شرح حدود الخامة. نفّذ تعديل اللوح الشمسي Solar panel فقط، وهو العنصر الموضح في صورة الهدف والمحدد في المحرر. اجعله أكثر تفصيلًا ووضوحًا واحترافية مع الحفاظ على شكل لوح شمسي، واستخدم أسلوب الخطوط ولون الأخضر والبِطانات الخفيفة من صورة الستايل، دون نسخ موضوع السحابة منها. استخدم revise_elements للرسم الحالي المحفوظ؛ حافظ على كل العناصر الأخرى والنصوص والصوت والتوقيت. افحص فريمًا أثناء الرسم وفريمًا نهائيًا باستخدام inspect_frame قبل إنهاء الرد. لا تحفظ ولا تفتح التصدير.',
        );
        expect(
          director.state.error,
          isEmpty,
          reason: director.state.session.messages.last.text,
        );
        await settleEditor(editor);
        final next = editor.state.project;
        final changed = next.scenes[index].graphics.firstWhere(
          (g) => g.id == panel.id,
        );
        expect(
          changed.svg,
          isNot(panel.svg),
          reason: director.state.session.messages.last.text,
        );
        for (final g in source.scenes[index].graphics.where(
          (g) => g.id != panel.id,
        )) {
          expect(
            next.scenes[index].graphics
                .firstWhere((n) => n.id == g.id)
                .toJson(),
            g.toJson(),
          );
        }
        expect(changed.rect, panel.rect);
        expect(changed.duration, panel.duration);
        expect(changed.delay, panel.delay);
        expect(
          next.scenes[index].audioClips.map((a) => a.toJson()).toList(),
          source.scenes[index].audioClips.map((a) => a.toJson()).toList(),
        );
        expect(
          next.scenes.map((s) => s.id).toList(),
          source.scenes.map((s) => s.id).toList(),
        );
        await File('${output.path}/after.png')
            .writeAsBytes(await tools.currentSceneImage());
        await File('${output.path}/project.mbsketch')
            .writeAsString(next.encode());
        expect(DoodleProject.decode(next.encode()).toJson(), next.toJson());
        final prepared = editor.state.plan!;
        final mp4 = await ExportService().mp4(
          prepared,
          DoodleRenderer(art),
          (_) {},
        );
        await File('${output.path}/video.mp4').writeAsBytes(mp4);
        for (final fraction in [.3, .65, 1.0]) {
          final picture = ui.PictureRecorder();
          DoodleRenderer(art).paintProject(
            ui.Canvas(picture),
            project.settings.size,
            prepared,
            prepared.duration * fraction,
            usePreviewCache: false,
          );
          final p = picture.endRecording();
          final image = await p.toImage(
            project.settings.size.width.round(),
            project.settings.size.height.round(),
          );
          try {
            final data = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File('${output.path}/frame-$fraction.png')
                .writeAsBytes(data.buffer.asUint8List());
          } finally {
            image.dispose();
            p.dispose();
          }
        }
        editor.undo();
        await settleEditor(editor);
        expect(editor.state.project.toJson(), source.toJson());
        editor.redo();
        await settleEditor(editor);
        expect(editor.state.project.toJson(), next.toJson());
        if (live && !screenshotOnly) {
          director.removeImage(DirectorImageRole.target);
          director.setEditScope(DirectorEditScope.scene);
          final wholeSource = editor.state.project;
          await director.send(
            'استخدم رسومات متجهة فقط. نفّذ الآن نفس الستايل الأخضر والبِطانات الخفيفة على كل رسومات المشهد الحالي: الشمس واللوح الشمسي والمصباح، مع تحسين التفاصيل بشكل متناسق واحترافي. حسّن ألوان العنوان والتسميات والوصلات أيضًا عبر التعديلات الأصلية، دون تغيير نص أو خط أو مقاس أو ترتيب أو توقيت أو صوت أو نقاط ارتباط. اجمع الرسومات الثلاثة وتنسيق النصوص والوصلات في عملية revise_elements واحدة. صورة الستايل فقط مرفقة الآن؛ الطلب يشمل المشهد كله. افحص فريمًا وسيطًا وآخر نهائيًا ثم أنهِ الرد. لا تحفظ ولا تفتح التصدير.',
          );
          expect(
            director.state.error,
            isEmpty,
            reason: director.state.session.messages.last.text,
          );
          await settleEditor(editor);
          final whole = editor.state.project;
          for (final before in wholeSource.scenes[index].graphics) {
            final after = whole.scenes[index].graphics.firstWhere(
              (g) => g.id == before.id,
            );
            expect(after.rect, before.rect);
            expect(after.duration, before.duration);
            expect(after.delay, before.delay);
            expect(after.text, before.text);
            expect(after.font, before.font);
            expect(after.fontSize, before.fontSize);
            expect(after.fontData, before.fontData);
            expect(after.groupId, before.groupId);
            if (before.text == null &&
                before.sourceJson['FlutterConnection'] is! Map) {
              expect(after.svg, isNot(before.svg), reason: before.name);
            }
          }
          expect(
            whole.scenes[index].audioClips.map((a) => a.toJson()).toList(),
            wholeSource.scenes[index].audioClips
                .map((a) => a.toJson())
                .toList(),
          );
          await File('${output.path}/whole-after.png')
              .writeAsBytes(await tools.currentSceneImage());
          await File('${output.path}/whole-project.mbsketch')
              .writeAsString(whole.encode());
          expect(DoodleProject.decode(whole.encode()).toJson(), whole.toJson());
          await File('${output.path}/whole-video.mp4').writeAsBytes(
            await ExportService().mp4(
              editor.state.plan!,
              DoodleRenderer(art),
              (_) {},
            ),
          );
          editor.undo();
          await settleEditor(editor);
          expect(editor.state.project.toJson(), wholeSource.toJson());
          editor.redo();
          await settleEditor(editor);
          expect(editor.state.project.toJson(), whole.toJson());
        }
        final capture = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData.dark(),
            home: RepaintBoundary(
              key: capture,
              child: VideoDirectorDialog(
                director: director,
                studio: studio,
                editor: editor,
                picker: FilePickerMemory(),
                audio: audio,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final image =
            await (capture.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        try {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          await File('${output.path}/ui.png')
              .writeAsBytes(data.buffer.asUint8List());
        } finally {
          image.dispose();
        }
        await File('${output.path}/conversation.json')
            .writeAsString(jsonEncode(director.state.session.toJson()));
        await File('${output.path}/validation.json').writeAsString(
          jsonEncode({
            'liveCodex': live,
            'selectedOnly': !screenshotOnly,
            'screenshotOnlyIdentification': screenshotOnly,
            'wholeSceneLiveReview': live && !screenshotOnly,
            'targetAndStyleImages': true,
            'nativeMp4': true,
            'mp4Bytes': mp4.length,
            'audioPreserved': true,
            'saveReopen': true,
            'undoRedo': true,
            'duration': prepared.duration,
          }),
        );
        debugPrint('DIRECTOR_REVISION_OUTPUT=${output.path}');
        await tester.pumpWidget(const SizedBox());
      } finally {
        await director.close();
        await audio.dispose();
        await studio.close();
        await editor.close();
        art.dispose();
      }
    },
    timeout: const Timeout(Duration(minutes: 12)),
  );
}
