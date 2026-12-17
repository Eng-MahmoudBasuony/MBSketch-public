import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/text_editing_dependencies.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../../core/platform/pick_bytes.dart';
import '../../../../core/document/domain/project.dart';
import '../../domain/contracts/saved_font_store.dart';
import 'formatted_text_controller.dart';
import 'text_editor_cubit.dart';
import 'text_font_cubit.dart';
import 'widgets/text_editor_layout.dart';
import 'widgets/text_editor_controls.dart';
import 'text_font_route.dart';

class TextEditorDialog extends StatefulWidget {
  const TextEditorDialog({
    super.key,
    required this.graphic,
    required this.editing,
    required this.pickFont,
    this.previewLoader,
    this.savedFonts,
    this.projectLayers = const [],
  });
  static Future<Graphic?> open(
    BuildContext context, {
    required Graphic? existing,
    required DoodleProject project,
    required FilePickerMemory memory,
  }) => showDialog<Graphic>(
    context: context,
    builder: (_) => TextEditorDialog(
      graphic: existing ?? Graphic(text: '', fontSize: 20),
      editing: existing != null,
      projectLayers: project.scenes.expand((scene) => scene.graphics),
      pickFont: () => pickBytes(
        ['ttf', 'otf'],
        memory: memory,
        location: PickerLocation.font,
      ),
    ),
  );

  final TextPreviewLoader? previewLoader;
  final Graphic graphic;
  final Iterable<Graphic> projectLayers;
  final bool editing;
  final Future<(String, Uint8List)?> Function() pickFont;
  final SavedFontStore? savedFonts;
  @override
  State<TextEditorDialog> createState() => _TextEditorDialogState();
}

class _TextEditorDialogState extends State<TextEditorDialog> {
  final _controlsKey = GlobalKey();
  late final cubit = TextEditorCubit(
    widget.graphic,
    loader: widget.previewLoader,
    resolveFonts: fontSession.familyResolver(widget.projectLayers).call,
  );
  late final text = FormattedTextController(widget.graphic);
  late final size = TextEditingController(
    text: widget.graphic.fontSize.toString(),
  );
  late final fontSession = createFontPicker(library: widget.savedFonts);
  bool get importing => fontSession.state.busy;
  @override
  void initState() {
    super.initState();
    text.addListener(changed);
    cubit.update(widget.graphic);
    fontSession.load();
  }

  void changed() => cubit.update(
    cubit.state.graphic.copyWith(
      text: text.text,
      name: text.text,
      formatRuns: text.runs,
    ),
  );
  @override
  void dispose() {
    text.removeListener(changed);
    text.dispose();
    size.dispose();
    fontSession.close();
    cubit.close();
    super.dispose();
  }

  void applyFont((String, String)? font) {
    if (!mounted || font == null) return;
    cubit.update(
      cubit.state.graphic.copyWith(
        font: font.$1,
        fontData: font.$2.isEmpty ? null : font.$2,
        clearFontData: font.$2.isEmpty,
        languageFonts: const TextLanguageFonts(),
      ),
      matchFonts: true,
    );
  }

  Future<void> fontPicker() async {
    applyFont(await chooseTextFont(context, fontSession, widget.pickFont));
  }

  Future<void> importAndSaveFont() async {
    final file = await widget.pickFont();
    if (file == null || !mounted) return;
    applyFont(await fontSession.save(file.$1, () async => file.$2));
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<TextFontCubit, TextFontState>(
        bloc: fontSession,
        builder: (context, fontState) =>
            BlocBuilder<TextEditorCubit, TextEditorState>(
              bloc: cubit,
              builder: (context, state) {
                final controls = TextEditorControls(
                  key: _controlsKey,
                  cubit: cubit,
                  text: text,
                  size: size,
                  fontState: fontState,
                  fontPicker: fontPicker,
                  importAndSaveFont: importAndSaveFont,
                );
                return TextEditorLayout(
                  controls: controls,
                  state: state,
                  editing: widget.editing,
                  importing: importing,
                );
              },
            ),
      );
}
