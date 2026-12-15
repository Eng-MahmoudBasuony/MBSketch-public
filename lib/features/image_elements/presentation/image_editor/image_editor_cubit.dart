import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/image_element.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/raster_artwork.dart';
import '../../../../core/rendering/artwork.dart';
import '../../domain/use_cases/image_edit_preparation.dart';
import '../../domain/image_color.dart';

part 'image_editor_state.dart';

typedef ImageEditPreparation = Future<Graphic> Function(Graphic draft);

/// Owns a local image draft. The shared artwork store and document/history
/// remain borrowed; closing the screen rejects late preparation results.
class ImageEditorCubit extends Cubit<ImageEditorState> {
  ImageEditorCubit(
    this.original,
    ArtworkStore artworks, {
    ImageEditPreparation? prepare,
  }) : _prepare = prepare ?? ((draft) => prepareImageEdit(draft, artworks)),
       _data = rasterArtwork(original)!,
       super(
         ImageEditorState(
           crop: rasterCrop(rasterArtwork(original)!),
           style: ImageElement.of(original)!.toJson(),
           delay: original.delay,
           duration: original.duration,
         ),
       ) {
    previewGraphic = original.copyWith(
      sourceJson: freezeSource({
        ...original.sourceJson,
        rasterArtworkKey: {
          ..._data,
          'crop': [0, 0, 1, 1],
        },
        imageElementKey: const ImageElement().toJson(),
      }),
    );
  }

  final Graphic original;
  final Map<String, dynamic> _data;
  final ImageEditPreparation _prepare;
  late final Graphic previewGraphic;
  int _generation = 0;

  bool validColor(String text) => parseImageColor(text) != null;

  void crop(Rect value) {
    if (!isClosed) emit(state.copyWith(crop: value));
  }

  void resetCrop() => crop(const Rect.fromLTWH(0, 0, 1, 1));

  void cropLeft(double percent) => crop(
    Rect.fromLTWH(
      (percent / 100).clamp(0, 1 - state.crop.width),
      state.crop.top,
      state.crop.width,
      state.crop.height,
    ),
  );

  void cropTop(double percent) => crop(
    Rect.fromLTWH(
      state.crop.left,
      (percent / 100).clamp(0, 1 - state.crop.height),
      state.crop.width,
      state.crop.height,
    ),
  );

  void cropWidth(double percent) => crop(
    Rect.fromLTWH(
      state.crop.left,
      state.crop.top,
      (percent / 100).clamp(.01, 1 - state.crop.left),
      state.crop.height,
    ),
  );

  void cropHeight(double percent) => crop(
    Rect.fromLTWH(
      state.crop.left,
      state.crop.top,
      state.crop.width,
      (percent / 100).clamp(.01, 1 - state.crop.top),
    ),
  );

  void delay(double value) {
    if (!isClosed) emit(state.copyWith(delay: value.clamp(0, 3600)));
  }

  void duration(double value) {
    if (!isClosed) emit(state.copyWith(duration: value.clamp(0, 3600)));
  }

  void padding(double value) => _style('padding', value.clamp(0, 1000));
  void radius(double value) => _style('radius', value.clamp(0, 1000));
  void borderWidth(double value) => _style('borderWidth', value.clamp(0, 100));

  void _style(String field, Object? value) {
    if (!isClosed) emit(state.copyWith(style: {...state.style, field: value}));
  }

  void entrance(String? value) {
    if (!isClosed) {
      emit(
        state.copyWith(
          style: {
            ...state.style,
            'entrance': value,
            'fadeIn': value == 'fadeIn',
          },
        ),
      );
    }
  }

  void background(bool enabled) {
    if (isClosed) return;
    emit(
      state.copyWith(
        style: {...state.style, 'backgroundColor': enabled ? 0xffffffff : null},
        invalidColors: {...state.invalidColors}..remove('backgroundColor'),
      ),
    );
  }

  void colorInput(String field, String text) {
    if (isClosed) return;
    final value = parseImageColor(text);
    final invalid = {...state.invalidColors};
    if (value == null) {
      invalid.add(field);
    } else {
      invalid.remove(field);
    }
    emit(
      state.copyWith(
        style: value == null ? state.style : {...state.style, field: value},
        invalidColors: invalid,
      ),
    );
  }

  Graphic _graphic(ImageEditorState snapshot) => original.copyWith(
    delay: snapshot.delay,
    duration: snapshot.duration,
    sourceJson: freezeSource({
      ...original.sourceJson,
      rasterArtworkKey: {
        ..._data,
        'crop': [
          snapshot.crop.left,
          snapshot.crop.top,
          snapshot.crop.width,
          snapshot.crop.height,
        ],
      },
      imageElementKey: snapshot.style,
    }),
  );

  Future<Graphic?> apply() async {
    if (isClosed || !state.canApply) return null;
    final request = ++_generation;
    final snapshot = state;
    emit(state.copyWith(applying: true, preparationFailed: false));
    try {
      final result = await _prepare(_graphic(snapshot));
      return !isClosed && request == _generation ? result : null;
    } catch (_) {
      if (!isClosed && request == _generation) {
        emit(state.copyWith(applying: false, preparationFailed: true));
      }
      return null;
    }
  }

  @override
  Future<void> close() {
    _generation++;
    return super.close();
  }
}
