import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart' show compute;

import '../../../core/document/domain/project.dart';
import '../../../core/rendering/local_trace_svg.dart';
import 'processing/artwork_completion_pixels.dart';
import '../../../core/generation/contracts/reference_image_ai.dart';
import 'ports/reference_vectorizer.dart';

// Eight decoded four-megapixel targets bound source storage to 128 MiB.
const completionBatchLimit = 8;
// Bound retained draft PNG and serialized SVG data, independently of jobs.
const completionDraftByteLimit = 32 * 1024 * 1024;
const completionSvgByteLimit = 8 * 1024 * 1024;
// Repair instructions describe one element, rather than an entire script.
const completionGuidanceLimit = 2000;
bool validCompletionGuidance(String text) =>
    text.trim().isNotEmpty && text.length <= completionGuidanceLimit;

class CompletionItem {
  const CompletionItem({
    required this.graphic,
    required this.original,
    required this.size,
    this.region,
    this.result,
    this.svg,
    this.approved = false,
    this.error,
    this.proposal,
    this.replaceMarkedPixels = false,
    this.guidance = '',
  });
  final Graphic graphic;
  final Uint8List original;
  final Size size;
  final Rect? region;
  final Uint8List? result, proposal;
  final String? svg;
  final bool approved, replaceMarkedPixels;
  final String? error;
  final String guidance;
  CompletionItem copyWith({
    Rect? region,
    Uint8List? proposal,
    Uint8List? result,
    String? svg,
    String? error,
    bool? approved,
    bool? replaceMarkedPixels,
    bool clearResult = false,
    String? guidance,
  }) => CompletionItem(
    graphic: graphic,
    original: original,
    size: size,
    region: region ?? this.region,
    proposal: guidance != null && guidance != this.guidance
        ? null
        : proposal ?? this.proposal,
    guidance: guidance ?? this.guidance,
    result: clearResult || (guidance != null && guidance != this.guidance)
        ? null
        : result ?? this.result,
    svg: clearResult || (guidance != null && guidance != this.guidance)
        ? null
        : svg ?? this.svg,
    error: error,
    approved: clearResult || (guidance != null && guidance != this.guidance)
        ? false
        : approved ?? this.approved,
    replaceMarkedPixels: replaceMarkedPixels ?? this.replaceMarkedPixels,
  );
  CompletionItem regionChanged(Rect region) =>
      copyWith(region: region, clearResult: true);
}

class CompletionState {
  const CompletionState({this.items = const [], this.busy = false, this.error});
  final List<CompletionItem> items;
  final bool busy;
  final String? error;
}

/// Borrows services. The dialog composition boundary owns cancellation/disposal.
/// No document mutation occurs while generating or reviewing candidates.
class ArtworkCompletionCubit extends Cubit<CompletionState> {
  ArtworkCompletionCubit({
    required this.images,
    required this.vectorizer,
    required this.model,
  }) : super(const CompletionState());
  final ReferenceImageAi images;
  final ReferenceVectorizer vectorizer;
  final String model;
  int _epoch = 0, _batchEpoch = 0;
  bool _batchRunning = false;

  Future<void> load(List<Graphic> graphics) async {
    final token = ++_epoch;
    emit(const CompletionState(busy: true));
    try {
      if (graphics.isEmpty ||
          graphics.length > completionBatchLimit ||
          graphics.map((g) => g.id).toSet().length != graphics.length) {
        throw const FormatException('Invalid repair selection');
      }
      if (graphics.fold<int>(
            0,
            (sum, graphic) => sum + (graphic.svg?.length ?? 0),
          ) >
          completionDraftByteLimit) {
        throw const FormatException('Repair draft exceeds size limit');
      }
      final items = <CompletionItem>[];
      // Refuse unsupported inputs as a batch, never silently drop selected art.
      for (final graphic in graphics) {
        if (isClosed || token != _epoch) return;
        final source = graphic.sourceJson['FlutterReferenceSource'];
        if (graphic.locked ||
            !graphic.visible ||
            graphic.text != null ||
            source is! Map ||
            source['png'] is! String) {
          throw const FormatException(
            'Select visible, unlocked reference images only.',
          );
        }
        final crop = source['crop'];
        if (crop is! List || crop.length != 4 || crop.any((v) => v is! num)) {
          throw const FormatException('Invalid reference image crop.');
        }
        final region = Rect.fromLTWH(
          (crop[0] as num).toDouble(),
          (crop[1] as num).toDouble(),
          (crop[2] as num).toDouble(),
          (crop[3] as num).toDouble(),
        );
        if (!validRepairRegion(region)) {
          throw const FormatException('Invalid reference image crop.');
        }
        if ((source['png'] as String).length >
            completionEncodedLimit * 4 ~/ 3 + 4) {
          throw const FormatException('Repair image exceeds the size limit');
        }
        final image = await decodeCompletionImage(
          base64Decode(source['png'] as String),
        );
        try {
          final recorder = PictureRecorder();
          final canvas = Canvas(recorder);
          final width = (image.width * region.width).round().clamp(
            1,
            image.width,
          );
          final height = (image.height * region.height).round().clamp(
            1,
            image.height,
          );
          canvas.drawImageRect(
            image,
            Rect.fromLTWH(
              region.left * image.width,
              region.top * image.height,
              region.width * image.width,
              region.height * image.height,
            ),
            Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
            Paint(),
          );
          final picture = recorder.endRecording();
          if (!supportsLocalTraceRepair(graphic.svg ?? '', width, height)) {
            picture.dispose();
            throw const FormatException('Unsupported repair trace');
          }
          final cutout = await picture.toImage(width, height);
          picture.dispose();
          try {
            items.add(
              CompletionItem(
                graphic: graphic,
                size: Size(width.toDouble(), height.toDouble()),
                original: await encodeCompletionImage(cutout),
              ),
            );
          } finally {
            cutout.dispose();
          }
        } finally {
          image.dispose();
        }
        if (items.fold<int>(
              0,
              (sum, item) =>
                  sum + item.original.length + (item.graphic.svg?.length ?? 0),
            ) >
            completionDraftByteLimit) {
          throw const FormatException('Repair draft exceeds size limit');
        }
      }
      if (!isClosed && token == _epoch) {
        emit(CompletionState(items: List.unmodifiable(items)));
      }
    } catch (_) {
      if (!isClosed && token == _epoch) {
        emit(
          const CompletionState(
            error: 'Select visible, unlocked reference images only.',
          ),
        );
      }
    }
  }

  void setRegion(int index, Rect region) {
    if (state.busy || !validRepairRegion(region)) return;
    final items = [...state.items];
    items[index] = items[index].regionChanged(region);
    emit(CompletionState(items: List.unmodifiable(items)));
  }

  Future<void> generate(int index, String guidance) async {
    if (state.busy || _batchRunning || !validCompletionGuidance(guidance)) {
      return;
    }
    setGuidance(index, guidance);
    await _generate(index, guidance);
  }

  bool get canGenerateMarked =>
      state.items.any((i) => i.region != null) &&
      state.items
          .where((i) => i.region != null)
          .every((i) => validCompletionGuidance(i.guidance));

  void setGuidance(int index, String guidance) {
    if (state.busy ||
        _batchRunning ||
        state.items[index].guidance == guidance) {
      return;
    }
    final items = [...state.items];
    items[index] = items[index].copyWith(guidance: guidance);
    emit(CompletionState(items: List.unmodifiable(items)));
  }

  Future<void> generateMarked() async {
    if (state.busy || _batchRunning || !canGenerateMarked) return;
    final batch = ++_batchEpoch;
    _batchRunning = true;
    try {
      for (var i = 0; i < state.items.length; i++) {
        if (isClosed || batch != _batchEpoch) return;
        if (state.items[i].region == null) continue;
        await _generate(i, state.items[i].guidance);
      }
    } finally {
      _batchRunning = false;
      if (!isClosed && batch == _batchEpoch) {
        emit(CompletionState(items: state.items, error: state.error));
      }
    }
  }

  Future<void> _generate(int index, String guidance) async {
    if (state.items[index].region == null ||
        !validCompletionGuidance(guidance)) {
      return;
    }
    final item = state.items[index];
    final region = item.region!;
    final token = ++_epoch;
    final reviewing = [...state.items];
    reviewing[index] = item.copyWith(clearResult: true);
    emit(CompletionState(items: List.unmodifiable(reviewing), busy: true));
    try {
      if (!await images.available()) {
        throw ReferenceImageFailure(ReferenceImageFailureCode.signInRequired);
      }
      final candidate = await images.generate(
        model: model,
        reference: item.original,
        target: item.original,
        prompt:
            'Edit the attached cutout only. Return a transparent PNG with exactly the same dimensions, framing, alignment and scale. '
            'Reconstruct ONLY the missing part in normalized rectangle left=${region.left}, top=${region.top}, width=${region.width}, height=${region.height}. '
            'Preserve all existing pixels, lettering, texture and intentional white fills. No new labels, objects, shadows or background. '
            'If hidden details are uncertain use the simplest continuation of existing edges. Element name (context only): ${item.graphic.name}. User describes the missing part: ${guidance.trim()}',
      );
      if (isClosed || token != _epoch) return;
      await _prepare(index, candidate, token);
    } catch (error) {
      _failure(index, token, error);
    }
  }

  Future<void> setReplaceMarkedPixels(int index, bool enabled) async {
    if (state.busy || _batchRunning) return;
    final items = [...state.items];
    items[index] = items[index].copyWith(
      replaceMarkedPixels: enabled,
      clearResult: true,
    );
    final candidate = items[index].proposal;
    final token = ++_epoch;
    emit(
      CompletionState(items: List.unmodifiable(items), busy: candidate != null),
    );
    if (candidate != null) {
      try {
        await _prepare(index, candidate, token);
      } catch (error) {
        _failure(index, token, error);
      }
    }
  }

  Future<void> _prepare(int index, Uint8List candidate, int token) async {
    final item = state.items[index], region = state.items[index].region!;
    final replaceRegion = item.replaceMarkedPixels ? region : null;
    final result = await composeRepair(
      item.original,
      candidate,
      region,
      protectExisting: !item.replaceMarkedPixels,
    );
    final addition = await repairAddition(
      item.original,
      result,
      replaceRegion: replaceRegion,
    );
    final svg = await compute(_appendRepair, (
      item.graphic.svg!,
      await vectorizer.trace(addition),
      replaceRegion,
    ));
    if (svg.length > completionSvgByteLimit ||
        state.items.fold<int>(
              svg.length + result.length + candidate.length,
              (sum, value) =>
                  sum +
                  value.original.length +
                  (value.graphic.id == item.graphic.id
                      ? 0
                      : (value.result?.length ?? 0) +
                            (value.proposal?.length ?? 0) +
                            (value.svg?.length ?? 0)),
            ) >
            completionDraftByteLimit) {
      throw const FormatException('Repair draft exceeds size limit');
    }
    if (isClosed || token != _epoch) return;
    final items = [...state.items];
    items[index] = item.copyWith(
      proposal: candidate,
      result: result,
      svg: svg,
      approved: false,
    );
    emit(CompletionState(items: List.unmodifiable(items), busy: _batchRunning));
  }

  void _failure(int index, int token, Object error) {
    if (isClosed || token != _epoch) return;
    final message = error is ReferenceImageFailure
        ? error.userMessage
        : 'Unable to prepare a safe repair. Original artwork is unchanged.';
    final failed = [...state.items];
    failed[index] = failed[index].copyWith(error: message, clearResult: true);
    emit(
      CompletionState(
        items: List.unmodifiable(failed),
        busy: _batchRunning,
        error: message,
      ),
    );
  }

  void approve(int index, bool approved) {
    if (state.busy) return;
    final item = state.items[index];
    if (item.result == null || item.svg == null) return;
    final items = [...state.items];
    items[index] = item.copyWith(approved: approved);
    emit(CompletionState(items: List.unmodifiable(items)));
  }

  Map<String, Graphic> approvedArtwork() => preparedArtwork(approvedOnly: true);
  Map<String, Graphic> preparedArtwork({bool approvedOnly = false}) => {
    for (final item in state.items.where(
      (i) => (!approvedOnly || i.approved) && i.result != null && i.svg != null,
    ))
      item.graphic.id: item.graphic.copyWith(
        svg: item.svg,
        sourceJson: {
          ...item.graphic.sourceJson,
          'FlutterReferenceSource': {
            'png': base64Encode(item.result!),
            'crop': [0, 0, 1, 1],
          },
        },
      ),
  };

  Future<void> cancel() async {
    ++_batchEpoch;
    ++_epoch;
    if (!isClosed) emit(CompletionState(items: state.items));
    try {
      await images.cancel();
    } finally {
      if (vectorizer case CancellableReferenceVectorizer native) {
        await native.cancel();
      }
    }
  }

  @override
  Future<void> close() {
    ++_batchEpoch;
    ++_epoch;
    return super.close();
  }
}

String _appendRepair((String, String, Rect?) pair) =>
    appendLocalTraceRepair(pair.$1, pair.$2, replaceRegion: pair.$3);
