part of 'artwork_completion_cubit.dart';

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
