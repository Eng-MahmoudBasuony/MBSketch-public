import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/font_sources.dart';
import '../../domain/contracts/saved_font_store.dart';

class TextFontState {
  TextFontState({
    List<(String, String)> fonts = const [],
    List<SavedFont> saved = const [],
    this.busy = false,
    this.error,
  }) : fonts = List.unmodifiable(fonts),
       saved = List.unmodifiable(saved);
  final List<(String, String)> fonts;
  final List<SavedFont> saved;
  final bool busy;
  final String? error;
}

/// Owns device discovery and persistent font operations. UI supplies file/dialog
/// results and consumes portable font bytes; it owns no library write workflow.
class TextFontCubit extends Cubit<TextFontState> {
  TextFontCubit({
    SavedFontStore? library,
    Future<List<(String, String)>> Function()? discover,
    Future<Uint8List> Function(String)? readDevice,
  }) : library = library ?? createSavedFontStore(),
       discover = discover ?? discoverDeviceFonts,
       readDevice = readDevice ?? readDeviceFont,
       super(TextFontState());
  final SavedFontStore library;
  final Future<List<(String, String)>> Function() discover;
  final Future<Uint8List> Function(String) readDevice;
  int _catalogEpoch = 0, _deviceEpoch = 0, _operationEpoch = 0;
  Future<void> load({bool refreshDevice = true}) async {
    final token = ++_catalogEpoch;
    final deviceToken = refreshDevice ? ++_deviceEpoch : _deviceEpoch;
    final savedFuture = library.list().catchError((_) => <SavedFont>[]);
    final fontsFuture = refreshDevice
        ? discover().catchError((_) => <(String, String)>[])
        : Future.value(state.fonts);
    final saved = await savedFuture;
    if (!isClosed && token == _catalogEpoch) {
      emit(
        TextFontState(
          fonts: state.fonts,
          saved: saved,
          busy: state.busy,
          error: state.error,
        ),
      );
    }
    final fonts = await fontsFuture;
    if (refreshDevice && !isClosed && deviceToken == _deviceEpoch) {
      emit(
        TextFontState(
          fonts: fonts,
          saved: state.saved,
          busy: state.busy,
          error: state.error,
        ),
      );
    }
  }

  Future<void> remove(SavedFont font) async {
    await library.remove(font);
    if (!isClosed) await load(refreshDevice: false);
  }

  Future<(String, String)?> open(
    String name,
    Future<Uint8List> Function() read, {
    bool throwOnFailure = false,
  }) => _run(
    () async {
      final bytes = await read();
      if (bytes.length > SavedFontStore.maxBytes) {
        throw const FormatException();
      }
      return (name, base64Encode(bytes));
    },
    'Unable to open this font file.',
    throwOnFailure: throwOnFailure,
  );
  Future<(String, String)?> save(
    String name,
    Future<Uint8List> Function() read, {
    bool throwOnFailure = false,
  }) => _run(
    () async {
      final stored = await library.save(name, await read());
      await load(refreshDevice: false);
      return (stored.name, base64Encode(await library.load(stored)));
    },
    'Unable to save this font file.',
    throwOnFailure: throwOnFailure,
  );
  Future<(String, String)?> resolve(
    String selection, {
    bool throwOnFailure = false,
  }) async {
    if (selection == 'automatic') return ('', '');
    if (selection == 'bundled' || selection == 'arabic') {
      return (selection == 'arabic' ? 'Noto Sans Arabic' : 'Noto Sans', '');
    }
    if (selection.startsWith('saved:')) {
      final entry = state.saved
          .where((font) => font.id == selection.substring(6))
          .firstOrNull;
      if (entry != null) {
        return open(
          entry.name,
          () => library.load(entry),
          throwOnFailure: throwOnFailure,
        );
      }
    }
    if (selection.startsWith('device:')) {
      final index = int.tryParse(selection.substring(7));
      if (index != null && index >= 0 && index < state.fonts.length) {
        final entry = state.fonts[index];
        return save(
          entry.$1,
          () => readDevice(entry.$2),
          throwOnFailure: throwOnFailure,
        );
      }
    }
    return null;
  }

  Future<(String, String)?> _run(
    Future<(String, String)> Function() operation,
    String error, {
    bool throwOnFailure = false,
  }) async {
    if (isClosed || state.busy) return null;
    final token = ++_operationEpoch;
    emit(TextFontState(fonts: state.fonts, saved: state.saved, busy: true));
    try {
      final result = await operation();
      if (isClosed || token != _operationEpoch) return null;
      emit(TextFontState(fonts: state.fonts, saved: state.saved));
      return result;
    } catch (_) {
      if (!isClosed && token == _operationEpoch) {
        emit(
          TextFontState(fonts: state.fonts, saved: state.saved, error: error),
        );
      }
      if (throwOnFailure) rethrow;
      return null;
    }
  }
}
