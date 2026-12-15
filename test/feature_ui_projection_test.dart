import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/export_destination.dart';
import 'package:mbsketch/features/project_settings/domain/project_settings_draft.dart';
import 'package:mbsketch/features/platform_export/presentation/platform_destination/platform_export_cubit.dart';
import 'package:mbsketch/features/export_session/presentation/export/export_choice_cubit.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_palettes_cubit.dart';

void main() {
  test(
    'video settings prepares immutable custom background and preset matches',
    () {
      final custom = ProjectSettingsDraft(
        title: 'custom',
        settings: const ProjectSettings(
          boardBackground: BoardBackground.graph,
          videoWidth: 1234,
          videoHeight: 800,
        ),
      );
      expect(custom.matchingPresetIndex, -1);
      expect(custom.quickBackgrounds, [
        BoardBackground.board,
        BoardBackground.graph,
        BoardBackground.black,
        BoardBackground.transparent,
      ]);
      expect(
        () => custom.quickBackgrounds.add(BoardBackground.cream),
        throwsUnsupportedError,
      );
      final preset = VideoPreset.all.first;
      final standard = custom.copyWith(
        settings: custom.settings.copyWith(
          videoWidth: preset.width,
          videoHeight: preset.height,
          boardBackground: BoardBackground.cream,
        ),
      );
      expect(standard.matchingPresetIndex, 0);
      expect(standard.quickBackgrounds[1], BoardBackground.cream);
      expect(custom.quickBackgrounds[1], BoardBackground.graph);
    },
  );

  test(
    'projection owner release preserves newer dialog and export preferences',
    () async {
      final cubit = PlatformExportCubit();
      addTearDown(() async {
        if (!cubit.isClosed) await cubit.close();
      });
      final source = DoodleProject();
      final first = Object(), second = Object();
      final destination = ExportDestination.all.first;
      cubit.configure(first, source, double.nan, true);
      final initial = cubit.state;
      cubit.configure(first, source, double.nan, true);
      expect(cubit.state, same(initial));
      cubit.toggle(destination.id);
      cubit.choose(destination.sizeKey, 'reviewed');
      cubit.configure(second, source, 10, true);
      final current = cubit.state;
      cubit.releaseProjection(first);
      expect(cubit.state, same(current));
      expect(cubit.state.projection!.destinations.single.id, destination.id);
      cubit.releaseProjection(second);
      expect(cubit.state.projection, isNull);
      expect(cubit.state.selected, {destination.id});
      expect(cubit.state.preferred[destination.sizeKey], 'reviewed');
    },
  );

  test(
    'format capability priority preserves transparency then platform reasons',
    () async {
      final opaque = ExportChoiceCubit.forSettings(
        const ProjectSettings(),
        mp4: true,
        proRes: true,
      );
      addTearDown(opaque.close);
      expect(opaque.state.format, 'mp4');
      expect(opaque.available.toList(), ['mp4', 'mov', 'zip']);
      final transparent = ExportChoiceCubit.forSettings(
        const ProjectSettings(boardBackground: BoardBackground.transparent),
        mp4: false,
        proRes: false,
        initialFormat: 'mp4',
      );
      addTearDown(transparent.close);
      expect(transparent.state.format, 'zip');
      expect(
        transparent.availability!.mp4Issue,
        ExportFormatIssue.transparency,
      );
      transparent.select('mp4');
      expect(transparent.state.format, 'zip');
    },
  );

  test(
    'palette validation normalizes unicode without writing or mutating',
    () async {
      final cubit = DrawingPalettesCubit();
      addTearDown(() async {
        if (!cubit.isClosed) await cubit.close();
      });
      final before = cubit.state;
      expect(cubit.validateName('  درس  ').name, 'درس');
      expect(cubit.validateName('  ').issue, PaletteNameIssue.invalid);
      expect(cubit.validateName(List.filled(40, '😀').join()).valid, isTrue);
      expect(
        cubit.validateName(List.filled(41, '😀').join()).issue,
        PaletteNameIssue.invalid,
      );
      expect(cubit.state, same(before));
      await cubit.close();
      expect(cubit.validateName('').issue, PaletteNameIssue.invalid);
      expect(cubit.validateName('Valid').issue, PaletteNameIssue.unavailable);
    },
  );
}
