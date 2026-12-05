import '../domain/studio_typography.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import '../../design_profiles/domain/design_profile.dart';
import '../../design_profiles/data/profile_ai_generation.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/document/domain/project.dart';
import '../../../core/rendering/artwork.dart';
import '../domain/studio_document.dart';
import '../domain/studio_starter_art.dart';
import 'studio_artwork_validation.dart';
import '../domain/studio_schema.dart';
import '../../../core/generation/contracts/studio_ai.dart';
import '../data/studio_repository.dart';
import '../data/studio_preferences.dart';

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

class StudioCubit extends Cubit<StudioState> {
  StudioCubit({
    this.preferences,
    this.initialProfile,
    required this.repository,
    required this.ai,
    required this.projectId,
    required this.size,
    required this.artworks,
  }) : super(StudioState()) {
    _accountSubscription = ai.accountChanges.listen((success) {
      if (_disposing || isClosed) return;
      if (success) {
        unawaited(connect());
      } else {
        emit(
          state.copyWith(
            loginPending: false,
            message: 'Sign-in failed. Please try again.',
          ),
        );
      }
    });
  }
  final StudioPreferences? preferences;
  final DesignProfile? initialProfile;
  late final StreamSubscription<bool> _accountSubscription;
  final Map<String, String> _choices = {};
  Future<void> _preferenceWrite = Future.value();
  bool _disposing = false;
  int _accountRevision = 0;
  final StudioRepository repository;
  final StudioAi ai;
  final String projectId;
  final Size size;
  final ArtworkStore artworks;
  int _epoch = 0;
  bool _working = false;
  Future<void> _inputWrite = Future.value();
  Future<void> _run(Future<void> Function(int epoch) operation) async {
    if (_working || isClosed) return;
    _working = true;
    await _inputWrite;
    if (isClosed) {
      _working = false;
      return;
    }
    final epoch = ++_epoch;
    emit(state.copyWith(busy: true, message: ''));
    try {
      await operation(epoch);
    } catch (e) {
      if (!isClosed && epoch == _epoch) {
        emit(state.copyWith(message: _message(e)));
      }
    } finally {
      _working = false;
      if (!isClosed) {
        emit(
          state.copyWith(
            busy: false,
            inputTokens: ai.inputTokens,
            outputTokens: ai.outputTokens,
          ),
        );
      }
    }
  }

  bool _current(int epoch) => !isClosed && epoch == _epoch;
  String _message(Object error) {
    if (error is FormatException) {
      return switch (error.message) {
        'Invalid path' => 'Drawing rejected: invalid SVG path syntax. Saved drawings are unchanged.',
        'Path outside drawing' => 'Drawing rejected: a path is empty or outside the drawing area. Saved drawings are unchanged.',
        'Invalid color' => 'Drawing rejected: unsupported color. Use #RRGGBB or none. Saved drawings are unchanged.',
        'Invisible path' => 'Drawing rejected: a path has neither stroke nor fill. Saved drawings are unchanged.',
        'Empty drawing' || 'Drawing has no drawable strokes' => 'Drawing rejected: no drawable strokes. Saved drawings are unchanged.',
        'Drawing too complex' => 'Drawing rejected: too much vector data. Saved drawings are unchanged.',
        'Drawing has unsupported SVG features' => 'Drawing rejected: unsupported SVG features. Saved drawings are unchanged.',
        _ =>
          'The generated result was invalid. Your previous draft is unchanged.',
      };
    }
    return switch (error.toString().replaceFirst('Exception: ', '')) {
      'profileVisionRequired' => 'This AI connection cannot send multiple reference images. Your saved work is unchanged.',
      'codexMissing' => 'Install Codex on this device, then reconnect.',
      'chatgptRequired' => 'Sign in with ChatGPT',
      'limitsUnknown' => 'Could not verify account limits. Try reconnecting.',
      'limitReached' =>
        'Your Codex limit is reached. Saved work is still available.',
      'loginFailed' => 'Could not open sign-in. Try again.',
      'connectionLost' =>
        'Connection lost. Saved drafts are available; reconnect to continue.',
      'cancelled' => 'Stopped. Completed drafts are saved.',
      _ => 'Could not complete this step. Your saved work is unchanged. Try again.',
    };
  }

  List<StudioAsset> get availableAssets => [
    ...state.library,
    ...studioStarterArt.where(
      (a) => !state.library.any(
        (saved) =>
            saved.element.concept == a.element.concept &&
            saved.style == a.style,
      ),
    ),
  ];

  List<StudioAsset> _planningAssets(
    String query,
    String style, {
    String? artworkKey,
  }) => [
    ...searchAssets(state.library, query, limit: 8, style: style),
    ...studioStarterArt.where(
      (a) =>
          a.style == style &&
          !state.library.any(
            (saved) =>
                saved.element.concept == a.element.concept &&
                saved.style == a.style,
          ),
    ),
  ].where((a) => a.artworkKey == (artworkKey ?? style)).toList();

  Future<void> load() async {
    await _run((epoch) async {
      try {
        _choices.addAll(await preferences?.read() ?? {});
      } catch (_) {
        /* Defaults remain usable. */
      }
      final library = await repository.assets();
      final doc =
          await repository.readDraft(projectId) ??
          StudioDocument(profile: initialProfile);
      if (_current(epoch)) {
        emit(
          state.copyWith(
            library: List.unmodifiable(library),
            document: doc,
            loaded: true,
          ),
        );
      }
    });
    if (!_disposing && !isClosed) await connect();
  }

  String _effortFor(StudioConnection connection, String model) {
    final supported = connection.efforts[model] ?? const <String>[];
    final saved = _choices['effort:$model'];
    if (supported.contains(saved)) return saved!;
    final recommended = connection.defaultEfforts[model];
    return supported.contains(recommended)
        ? recommended!
        : supported.firstOrNull ?? '';
  }

  Future<void> connect() async {
    if (_disposing || isClosed) return;
    final revision = ++_accountRevision;
    emit(state.copyWith(connecting: true));
    try {
      final connection = await ai.connect();
      if (_disposing || isClosed || revision != _accountRevision) return;
      final preferred = _choices['model'] ?? state.model;
      final model = connection.models.contains(preferred)
          ? preferred
          : connection.model;
      emit(
        state.copyWith(
          connection: connection,
          model: model,
          effort: _effortFor(connection, model),
          connecting: false,
          loginPending: connection.signedIn ? false : state.loginPending,
          message: connection.signedIn
              ? 'Signed in successfully.'
              : 'Sign in with ChatGPT',
        ),
      );
    } catch (e) {
      if (!_disposing && !isClosed && revision == _accountRevision) {
        emit(state.copyWith(connecting: false, message: _message(e)));
      }
    }
  }

  Future<void> login() async {
    if (state.busy || state.loginPending || _disposing || isClosed) return;
    emit(
      state.copyWith(
        loginPending: true,
        message: 'Finish signing in in your browser. This page updates automatically.',
      ),
    );
    try {
      await ai.login();
    } catch (e) {
      if (!_disposing && !isClosed) {
        emit(state.copyWith(loginPending: false, message: _message(e)));
      }
    }
  }

  Future<void> logout() => _run((epoch) async {
    ++_accountRevision;
    await ai.logout();
    if (_current(epoch)) {
      ++_accountRevision;
      emit(
        state.copyWith(
          connection: const StudioConnection(),
          model: '',
          effort: '',
          connecting: false,
          loginPending: false,
          message: 'Signed out. Your saved work is still available.',
        ),
      );
    }
  });
  void _saveChoices() {
    final snapshot = Map<String, String>.of(_choices);
    _preferenceWrite = _preferenceWrite
        .then((_) async {
          await preferences?.write(snapshot);
        })
        .catchError((Object _) {
          if (!_disposing && !isClosed) {
            emit(
              state.copyWith(
                message: 'Could not save model preferences. Your current selection still works.',
              ),
            );
          }
        });
  }

  void selectModel(String model) {
    if (!state.busy && state.connection.models.contains(model)) {
      _choices['model'] = model;
      emit(
        state.copyWith(
          model: model,
          effort: _effortFor(state.connection, model),
        ),
      );
      _saveChoices();
    }
  }

  void selectEffort(String effort) {
    if (!state.busy &&
        (state.connection.efforts[state.model] ?? []).contains(effort)) {
      _choices['effort:${state.model}'] = effort;
      emit(state.copyWith(effort: effort));
      _saveChoices();
    }
  }

  Future<void> setProfile(DesignProfile? profile) => _run((epoch) async {
    final snapshot = profile == null
        ? null
        : DesignProfile.fromJson(profile.toJson());
    if (jsonEncode(state.document.profile?.toJson()) ==
        jsonEncode(snapshot?.toJson())) {
      return;
    }
    await _persistDocument(
      state.document.copyWith(
        profile: snapshot,
        clearProfile: snapshot == null,
      ),
      epoch,
    );
    if (_current(epoch)) {
      emit(
        state.copyWith(
          message: 'Profile selected for the next plan. Existing artwork and manual edits are unchanged.',
        ),
      );
    }
  });

  Future<void> setTextFont(
    StudioTextRole role,
    StudioTextFont font, {
    StudioTextLanguage? language,
  }) => setDesign(
    StudioTypography.withFont(
      state.document.design,
      role,
      font,
      language: language,
    ),
  );

  Future<void> setTextLanguageMode(StudioTextRole role, bool enabled) =>
      setDesign(
        StudioTypography.withLanguageMode(state.document.design, role, enabled),
      );

  Future<void> setDrawingStyle(String style) =>
      setDesign(state.document.design.copyWith(style: style));

  Future<void> setDesign(StudioDesign design) => _run((epoch) async {
    design = StudioDesign.fromJson(design.toJson());
    final old = state.document;
    if (jsonEncode(old.design.toJson()) == jsonEncode(design.toJson())) return;
    final fontsChanged =
        jsonEncode(old.design.titleLanguages.toJson()) !=
            jsonEncode(design.titleLanguages.toJson()) ||
        jsonEncode(old.design.bodyLanguages.toJson()) !=
            jsonEncode(design.bodyLanguages.toJson()) ||
        jsonEncode(old.design.titleFont.toJson()) !=
            jsonEncode(design.titleFont.toJson()) ||
        jsonEncode(old.design.bodyFont.toJson()) !=
            jsonEncode(design.bodyFont.toJson());
    final replaced = <String>{};
    final scenes = old.scenes.map((scene) {
      if (!fontsChanged || !scene.elements.any((e) => e.isText)) return scene;
      replaced.add(scene.id);
      return StudioScene(
        title: scene.title,
        narration: scene.narration,
        visual: scene.visual,
        layout: scene.layout,
        links: scene.links,
        elements: scene.elements,
      );
    }).toList();
    final next = old.copyWith(
      design: design,
      clearProfile: true,
      scenes: scenes,
      approved: old.approved.difference(replaced),
    );
    // No inference is needed to change typography. Validate the embedded font
    // through the shared engine before saving or replacing approved draft IDs.
    if (fontsChanged) {
      for (final scene in next.scenes.where(next.ready)) {
        for (final graphic
            in next
                .buildScene(scene, size)
                .graphics
                .where((g) => g.text != null)) {
          await artworks.load(graphic);
        }
      }
    }
    await _save(next, epoch);
    if (_current(epoch)) {
      emit(
        state.copyWith(
          message: old.scenes.isNotEmpty && old.plannedStyle != design.style
              ? 'The new drawing style applies when you plan again. Existing drawings are kept.'
              : 'Design settings saved. Font changes do not use AI tokens.',
        ),
      );
    }
  });

  Future<void> setSceneLayout(String layout) => _run((epoch) async {
    final scene = state.scene;
    if (scene == null ||
        !studioLayouts.contains(layout) ||
        scene.layout == layout) {
      return;
    }
    if (layout != 'free' && scene.elements.where((e) => !e.isText).length > 7) {
      return;
    }
    final changed = composeStudioScene(
      StudioScene(
        title: scene.title,
        narration: scene.narration,
        visual: scene.visual,
        elements: scene.elements,
        layout: layout,
        links: scene.links,
      ),
      size.aspectRatio,
    );
    final scenes = [...state.document.scenes];
    scenes[state.selected] = changed;
    await _save(
      state.document.copyWith(
        scenes: scenes,
        approved: {...state.document.approved}..remove(scene.id),
      ),
      epoch,
    );
    if (_current(epoch)) {
      emit(
        state.copyWith(
          message:
              'Layout updated locally. Review the preview before approval.',
        ),
      );
    }
  });

  void select(int index) {
    if (index >= 0 && index < state.document.scenes.length) {
      emit(state.copyWith(selected: index));
    }
  }

  Future<void> _save(StudioDocument document, int epoch) async {
    if (!_current(epoch)) return;
    final usedIds = document.scenes
        .expand((s) => s.elements)
        .map((e) => e.assetId)
        .toSet();
    document = document.copyWith(
      assets: {
        for (final entry in document.assets.entries)
          if (usedIds.contains(entry.key)) entry.key: entry.value,
      },
    );
    await _persistDocument(document, epoch);
  }

  Future<void> _persistDocument(StudioDocument document, int epoch) async {
    if (!_current(epoch)) return;
    await repository.saveDraft(projectId, document);
    if (_current(epoch)) emit(state.copyWith(document: document));
  }

  Future<void> saveInput(String script, String brief) {
    if (_working || isClosed) return Future.value();
    final next = _inputWrite.then((_) async {
      if (isClosed) return;
      checkedText(script, 24000, empty: true);
      checkedText(brief, 2000, empty: true);
      final document = state.document.copyWith(
        inputScript: script,
        inputBrief: brief,
      );
      await repository.saveDraft(projectId, document);
      if (!isClosed) emit(state.copyWith(document: document, message: ''));
    });
    _inputWrite = next.catchError((Object error) {
      if (!isClosed) emit(state.copyWith(message: _message(error)));
    });
    return _inputWrite;
  }

  Future<void> plan(String script, String brief, {int sceneCount = 0}) => _run((
    epoch,
  ) async {
    script = checkedText(script, 24000);
    brief = checkedText(brief, 2000, empty: true);
    if (sceneCount < 0 || sceneCount > 24) {
      throw const FormatException('Invalid scene count');
    }
    if (state.document.scenes.isNotEmpty &&
        (sceneCount == 0 || state.document.scenes.length == sceneCount) &&
        script == state.document.script &&
        brief == state.document.brief &&
        jsonEncode(state.document.nextDesign.toJson()) ==
            jsonEncode(state.document.design.toJson()) &&
        state.document.nextDesign.style == state.document.plannedStyle &&
        (state.document.profile?.artworkKey ?? state.document.design.style) ==
            state.document.drawingArtworkKey) {
      emit(
        state.copyWith(message: 'Using your saved plan. No AI request needed.'),
      );
      return;
    }
    // Persist new input while retaining the last complete plan, even on failure.
    await _save(
      state.document.copyWith(inputScript: script, inputBrief: brief),
      epoch,
    );
    if (!_current(epoch)) return;
    if (!state.connection.signedIn || state.model.isEmpty) {
      throw Exception('chatgptRequired');
    }
    final candidates = _planningAssets(
      '$script $brief',
      state.document.nextDesign.style,
      artworkKey: state.document.profile?.artworkKey,
    );
    final response = await generateProfileJson(
      ai,
      profile: state.document.profile,
      instructions:
          '${studioPlanningInstructions(state.document.nextDesign.style)}${sceneCount == 0 ? '' : ' Return exactly $sceneCount complete scenes, preserving all narration in order.'}',
      prompt: jsonEncode({
        'script': script,
        'brief': brief,
        'style': state.document.nextDesign.style,
        'aspectRatio': size.width / size.height,
        'library': candidates.map((a) => a.summary).toList(),
      }),
      schema: studioPlanSchema,
      model: state.model,
      effort: state.effort,
    );
    if (!_current(epoch)) return;
    final raw = checkedList(response['scenes'], 24);
    if (raw.isEmpty) throw const FormatException('Empty plan');
    if (sceneCount != 0 && raw.length != sceneCount) {
      throw const FormatException('Scene count mismatch');
    }
    final assets = <String, StudioAsset>{};
    final scenes = <StudioScene>[];
    for (final value in raw) {
      final scene = composeStudioScene(
        StudioScene.fromJson(object(value), generated: true),
        size.aspectRatio,
      );
      final elements = <StudioElement>[];
      for (final e in scene.elements) {
        final byConcept = availableAssets
            .where(
              (a) =>
                  a.artworkKey ==
                      (state.document.profile?.artworkKey ??
                          state.document.nextDesign.style) &&
                  a.element.concept == e.concept,
            )
            .firstOrNull;
        final chosen =
            candidates.where((a) => a.id == e.assetId).firstOrNull ?? byConcept;
        if (!e.isText && chosen != null) {
          assets[chosen.id] = chosen;
          elements.add(e.withAsset(chosen.id));
        } else {
          elements.add(e.withAsset(''));
        }
      }
      scenes.add(scene.withElements(elements));
    }
    await _save(
      StudioDocument(
        design: state.document.nextDesign,
        profile: state.document.profile,
        plannedProfile: state.document.profile,
        plannedStyle: state.document.nextDesign.style,
        script: script,
        brief: brief,
        inputScript: script,
        inputBrief: brief,
        summary: checkedText(response['summary'], 2000),
        scenes: scenes,
        assets: assets,
      ),
      epoch,
    );
    if (_current(epoch)) {
      emit(
        state.copyWith(
          selected: 0,
          message: 'Plan saved. Review scenes, then generate missing drawings.',
        ),
      );
    }
  });
  Future<void> generateScene() => _run((epoch) async {
    final scene = state.scene;
    if (scene == null) return;
    for (final element in scene.elements) {
      if (!_current(epoch)) return;
      final currentScene = state.document.scenes.firstWhere(
        (s) => s.id == scene.id,
      );
      final e = currentScene.elements[scene.elements.indexOf(element)];
      if (e.isText || state.document.assetFor(e) != null) continue;
      final known = [...state.document.assets.values, ...availableAssets]
          .where(
            (a) =>
                a.element.concept == e.concept &&
                a.artworkKey == state.document.drawingArtworkKey,
          )
          .firstOrNull;
      StudioAsset asset;
      if (known != null) {
        asset = known;
      } else {
        if (!state.connection.signedIn || state.model.isEmpty) {
          throw Exception('chatgptRequired');
        }
        emit(state.copyWith(message: 'Generating missing drawings…'));
        final result = await generateProfileJson(
          ai,
          profile: state.document.drawingProfile,
          instructions: studioIllustrationInstructions(
            state.document.drawingStyle,
          ),
          prompt: jsonEncode({
            'object': e.toJson()..remove('assetId'),
            'story': state.document.summary,
            'brief': state.document.brief,
            'scene': scene.visual,
            'style': state.document.drawingStyle,
          }),
          schema: studioDrawingSchema,
          model: state.model,
          effort: state.effort,
        );
        if (!_current(epoch)) return;
        asset = StudioAsset.fromDrawing(
          e,
          result,
          model: state.model,
          style: state.document.drawingStyle,
          profileKey:
              state.document.drawingArtworkKey == state.document.drawingStyle
              ? ''
              : state.document.drawingArtworkKey,
        );
        final art = await artworks.load(Graphic(svg: asset.svg));
        validateStudioArtwork(art);
      }
      // Share the same geometry across repeated uses; placements remain independent.
      final nextScenes = [
        for (final s in state.document.scenes)
          s.withElements([
            for (final item in s.elements)
              !item.isText && item.concept == e.concept && item.assetId.isEmpty
                  ? item.withAsset(asset.id)
                  : item,
          ]),
      ];
      await _save(
        state.document.copyWith(
          scenes: nextScenes,
          assets: {...state.document.assets, asset.id: asset},
        ),
        epoch,
      );
    }
    if (_current(epoch)) {
      emit(
        state.copyWith(
          message:
              'Preview ready. Check the drawing animation before approval.',
        ),
      );
    }
  });
  Future<void> useAsset(int elementIndex, StudioAsset asset) =>
      _run((epoch) async {
        final scene = state.scene;
        if (scene == null ||
            elementIndex < 0 ||
            elementIndex >= scene.elements.length ||
            scene.elements[elementIndex].isText) {
          return;
        }
        final elements = [...scene.elements];
        elements[elementIndex] = elements[elementIndex].withAsset(asset.id);
        final scenes = [...state.document.scenes];
        scenes[state.selected] = StudioScene(
          title: scene.title,
          narration: scene.narration,
          visual: scene.visual,
          layout: scene.layout,
          links: scene.links,
          elements: elements,
        );
        await _save(
          state.document.copyWith(
            scenes: scenes,
            assets: {...state.document.assets, asset.id: asset},
            approved: {...state.document.approved}..remove(scene.id),
          ),
          epoch,
        );
      });
  Future<void> reviseScene(String instruction) => _run((epoch) async {
    final scene = state.scene;
    if (scene == null) return;
    instruction = checkedText(instruction, 1000);
    if (!state.connection.signedIn) throw Exception('chatgptRequired');
    final candidates = _planningAssets(
      '${scene.visual} $instruction',
      state.document.drawingStyle,
      artworkKey: state.document.drawingArtworkKey,
    );
    final result = await generateProfileJson(
      ai,
      profile: state.document.drawingProfile,
      instructions:
          '${studioPlanningInstructions(state.document.drawingStyle)} Return exactly one revised scene. Keep matching existing asset IDs, concepts and text unless changes are requested.',
      prompt: jsonEncode({
        'summary': state.document.summary,
        'brief': state.document.brief,
        'scene': scene.toJson(),
        'revision': instruction,
        'aspectRatio': size.width / size.height,
        'library': [
          ...candidates.map((a) => a.summary),
          ...scene.elements
              .where((e) => !e.isText && state.document.assetFor(e) != null)
              .map((e) => state.document.assetFor(e)!.summary),
        ],
      }),
      schema: studioPlanSchema,
      model: state.model,
      effort: state.effort,
    );
    if (!_current(epoch)) return;
    final raw = checkedList(result['scenes'], 1);
    if (raw.length != 1) throw const FormatException('Expected one scene');
    final proposed = composeStudioScene(
      StudioScene.fromJson(object(raw.single), generated: true),
      size.aspectRatio,
    );
    final assets = {...state.document.assets};
    final elements = <StudioElement>[];
    for (final e in proposed.elements) {
      final choices = [
        ...assets.values,
        ...availableAssets,
      ].where((a) => a.artworkKey == state.document.drawingArtworkKey);
      final a =
          choices.where((a) => a.id == e.assetId).firstOrNull ??
          choices.where((a) => a.element.concept == e.concept).firstOrNull;
      if (a != null && !e.isText) {
        assets[a.id] = a;
        elements.add(e.withAsset(a.id));
      } else {
        elements.add(e.withAsset(''));
      }
    }
    final scenes = [...state.document.scenes];
    final index = scenes.indexWhere((s) => s.id == scene.id);
    scenes[index] = StudioScene(
      title: proposed.title,
      narration: proposed.narration,
      visual: proposed.visual,
      layout: proposed.layout,
      links: proposed.links,
      elements: elements,
    );
    await _save(
      state.document.copyWith(
        scenes: scenes,
        assets: assets,
        approved: {...state.document.approved}..remove(scene.id),
      ),
      epoch,
    );
  });
  Future<void> redrawElement(int index, String instruction) => _run((
    epoch,
  ) async {
    final scene = state.scene;
    if (scene == null ||
        index < 0 ||
        index >= scene.elements.length ||
        scene.elements[index].isText) {
      return;
    }
    instruction = checkedText(instruction, 1000);
    if (!state.connection.signedIn) throw Exception('chatgptRequired');
    final element = scene.elements[index];
    final result = await generateProfileJson(
      ai,
      profile: state.document.drawingProfile,
      instructions: studioIllustrationInstructions(state.document.drawingStyle),
      prompt: jsonEncode({
        'object': element.toJson(),
        'revision': instruction,
        'previousDrawing': state.document.assetFor(element)?.svg,
        'story': state.document.summary,
        'style': state.document.drawingStyle,
      }),
      schema: studioDrawingSchema,
      model: state.model,
      effort: state.effort,
    );
    if (!_current(epoch)) return;
    final asset = StudioAsset.fromDrawing(
      element,
      result,
      model: state.model,
      style: state.document.drawingStyle,
      profileKey:
          state.document.drawingArtworkKey == state.document.drawingStyle
          ? ''
          : state.document.drawingArtworkKey,
    );
    final art = await artworks.load(Graphic(svg: asset.svg));
    validateStudioArtwork(art);
    final elements = [...scene.elements];
    elements[index] = element.withAsset(asset.id);
    final scenes = [...state.document.scenes];
    scenes[state.selected] = StudioScene(
      title: scene.title,
      narration: scene.narration,
      visual: scene.visual,
      layout: scene.layout,
      links: scene.links,
      elements: elements,
    );
    await _save(
      state.document.copyWith(
        scenes: scenes,
        assets: {...state.document.assets, asset.id: asset},
        approved: {...state.document.approved}..remove(scene.id),
      ),
      epoch,
    );
  });

  Future<void> approveScene() => _run((epoch) async {
    final scene = state.scene;
    if (scene == null || !state.document.ready(scene)) return;
    for (final e in scene.elements.where((e) => !e.isText)) {
      final asset = state.document.assetFor(e)!;
      final art = await artworks.load(Graphic(svg: asset.svg));
      validateStudioArtwork(art);
      await repository.approve(asset);
    }
    await _save(
      state.document.copyWith(approved: {...state.document.approved, scene.id}),
      epoch,
    );
    final library = await repository.assets();
    if (_current(epoch)) {
      emit(
        state.copyWith(
          library: List.unmodifiable(library),
          message: 'Scene approved. Its drawings are saved for reuse.',
        ),
      );
    }
  });
  List<Scene> approvedScenes() => [
    for (final s in state.document.scenes)
      if (state.document.approved.contains(s.id))
        state.document.buildScene(s, size),
  ];
  Future<void> openLibrary() => _run((_) => repository.showLibrary());
  Future<void> cancel() async {
    ++_epoch;
    await ai.cancel();
    if (!isClosed) {
      emit(state.copyWith(message: 'Stopped. Completed drafts are saved.'));
    }
  }

  @override
  Future<void> close() async {
    _disposing = true;
    ++_accountRevision;
    ++_epoch;
    await _accountSubscription.cancel();
    await ai.close();
    await _preferenceWrite;
    await _inputWrite;
    return super.close();
  }
}
