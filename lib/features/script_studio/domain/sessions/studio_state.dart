part of 'studio_cubit.dart';

class StudioState {
  StudioState({
    StudioDocument? document,
    this.library = const [],
    this.connection = const StudioConnection(),
    this.model = '',
    this.effort = '',
    this.connecting = false,
    this.loginPending = false,
    this.busy = false,
    this.loaded = false,
    this.selected = 0,
    this.message = '',
    this.inputTokens = 0,
    this.outputTokens = 0,
  }) : document = document ?? StudioDocument();
  final StudioDocument document;
  final List<StudioAsset> library;
  final StudioConnection connection;
  final String model, effort, message;
  final bool busy, loaded, connecting, loginPending;
  final int selected, inputTokens, outputTokens;
  StudioState copyWith({
    StudioDocument? document,
    List<StudioAsset>? library,
    StudioConnection? connection,
    String? model,
    String? effort,
    bool? connecting,
    bool? loginPending,
    bool? busy,
    bool? loaded,
    int? selected,
    String? message,
    int? inputTokens,
    int? outputTokens,
  }) => StudioState(
    document: document ?? this.document,
    library: library ?? this.library,
    connection: connection ?? this.connection,
    model: model ?? this.model,
    effort: effort ?? this.effort,
    connecting: connecting ?? this.connecting,
    loginPending: loginPending ?? this.loginPending,
    busy: busy ?? this.busy,
    loaded: loaded ?? this.loaded,
    selected: selected ?? this.selected,
    message: message ?? this.message,
    inputTokens: inputTokens ?? this.inputTokens,
    outputTokens: outputTokens ?? this.outputTokens,
  );
  StudioScene? get scene => document.scenes.isEmpty
      ? null
      : document.scenes[selected.clamp(0, document.scenes.length - 1)];
}
