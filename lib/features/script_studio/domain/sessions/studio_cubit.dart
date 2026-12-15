import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/generation/contracts/studio_ai.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../design_profiles/domain/design_profile.dart';
import '../contracts/studio_preferences.dart';
import '../contracts/studio_repository.dart';
import '../studio_artwork_validation.dart';
import '../studio_asset_catalog.dart';
import '../studio_document.dart';
import '../studio_document_edits.dart';
import '../studio_failure_message.dart';
import '../studio_schema.dart';
import '../studio_typography.dart';
import '../use_cases/complete_scene_drawings.dart';
import '../use_cases/prepare_studio_design.dart';
import '../use_cases/prepare_studio_plan.dart';
import '../use_cases/request_studio_drawing.dart';
import '../use_cases/request_studio_plan.dart';

part 'studio_account_session.dart';
part 'studio_state.dart';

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
    _account = _StudioAccountSession(
      ai: ai,
      preferences: preferences,
      read: () => state,
      emit: emit,
    );
  }
  late final _StudioAccountSession _account;
  final StudioPreferences? preferences;
  final DesignProfile? initialProfile;
  bool _disposing = false;
  final StudioRepository repository;
  final StudioAi ai;
  final String projectId;
  final Size size;
  final ArtworkStore artworks;
  int _epoch = 0;
  bool _working = false;
  Future<void> _inputWrite = Future.value();
  Future<void> _run(Future<void> Function(int epoch) operation) async {
    if (_working || _disposing || isClosed) return;
    _working = true;
    final epoch = ++_epoch;
    await _inputWrite;
    if (!_current(epoch)) {
      _working = false;
      return;
    }
    emit(state.copyWith(busy: true, message: ''));
    try {
      await operation(epoch);
    } catch (e) {
      if (_current(epoch)) {
        emit(state.copyWith(message: studioFailureMessage(e)));
      }
    } finally {
      _working = false;
      if (!_disposing && !isClosed) {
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

  bool _current(int epoch) => !_disposing && !isClosed && epoch == _epoch;

  StudioAssetCatalog get _catalog => StudioAssetCatalog(state.library);
  List<StudioAsset> get availableAssets => _catalog.availableAssets;
  List<StudioAsset> assetChoicesFor(StudioElement element) =>
      _catalog.assetChoicesFor(element, state.document.drawingStyle);

  Future<void> load() async {
    await _run((epoch) async {
      await _account.loadChoices();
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

  Future<void> connect() => _account.connect();
  Future<void> login() => _account.login();
  Future<void> logout() =>
      _run((epoch) => _account.logout(() => _current(epoch)));
  void selectModel(String model) => _account.selectModel(model);
  void selectEffort(String effort) => _account.selectEffort(effort);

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
    final old = state.document;
    final next = await prepareStudioDesign(
      old: old,
      design: design,
      artworks: artworks,
      size: size,
    );
    if (next == null) return;
    await _save(next, epoch);
    if (_current(epoch)) {
      emit(
        state.copyWith(
          message:
              old.scenes.isNotEmpty && old.plannedStyle != next.design.style
              ? 'The new drawing style applies when you plan again. Existing drawings are kept.'
              : 'Design settings saved. Font changes do not use AI tokens.',
        ),
      );
    }
  });

  Future<void> setSceneLayout(String layout) => _run((epoch) async {
    final scene = state.scene;

    if (scene == null) return;
    final next = state.document.changingLayout(scene, layout, size.aspectRatio);
    if (next == null) return;
    await _save(next, epoch);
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

    await _persistDocument(document.retainingUsedAssets(), epoch);
  }

  Future<void> _persistDocument(StudioDocument document, int epoch) async {
    if (!_current(epoch)) return;
    await repository.saveDraft(projectId, document);
    if (_current(epoch)) emit(state.copyWith(document: document));
  }

  Future<void> saveInput(String script, String brief) {
    if (_working || _disposing || isClosed) return Future.value();
    final next = _inputWrite.then((_) async {
      // close() drains input accepted before disposal.
      if (isClosed) return;
      checkedText(script, 24000, empty: true);
      checkedText(brief, 2000, empty: true);
      final document = state.document.copyWith(
        inputScript: script,
        inputBrief: brief,
      );
      await repository.saveDraft(projectId, document);
      if (!_disposing && !isClosed) {
        emit(state.copyWith(document: document, message: ''));
      }
    });
    _inputWrite = next.catchError((Object error) {
      if (!_disposing && !isClosed) {
        emit(state.copyWith(message: studioFailureMessage(error)));
      }
    });
    return _inputWrite;
  }

  RequestStudioPlan _planning(int epoch) => RequestStudioPlan(
    ai: ai,
    document: state.document,
    catalog: _catalog,
    model: state.model,
    effort: state.effort,
    aspectRatio: size.aspectRatio,
    active: () => _current(epoch),
  );
  Future<StudioAsset?> _draw(
    int epoch,
    StudioScene scene,
    StudioElement element, {
    String? revision,
  }) => requestStudioDrawing(
    ai: ai,
    document: state.document,
    element: element,
    scene: scene,
    model: state.model,
    effort: state.effort,
    artworks: artworks,
    active: () => _current(epoch),
    revision: revision,
  );
  Future<void> plan(String script, String brief, {int sceneCount = 0}) => _run((
    epoch,
  ) async {
    script = checkedText(script, 24000);
    brief = checkedText(brief, 2000, empty: true);
    if (sceneCount < 0 || sceneCount > 24) {
      throw const FormatException('Invalid scene count');
    }
    if (canReuseStudioPlan(state.document, script, brief, sceneCount)) {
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

    final plan = await _planning(epoch).plan(script, brief, sceneCount);
    if (plan == null || !_current(epoch)) return;
    await _save(plan, epoch);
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
    await completeSceneDrawings(
      scene: scene,
      active: () => _current(epoch),
      read: () => state.document,
      catalog: _catalog,
      generate: (element) {
        if (!state.connection.signedIn || state.model.isEmpty) {
          throw Exception('chatgptRequired');
        }
        emit(state.copyWith(message: 'Generating missing drawings…'));
        return _draw(epoch, scene, element);
      },
      save: (document) => _save(document, epoch),
    );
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

        await _save(
          state.document.replacingAsset(scene, elementIndex, asset),
          epoch,
        );
      });
  Future<void> improveComposition() async {
    final scene = state.scene;
    if (scene == null || state.busy) return;
    await reviseScene(
      studioCompositionInstruction(studioCompositionWarnings(scene)),
    );
  }

  Future<void> reviseScene(String instruction) => _run((epoch) async {
    final scene = state.scene;
    if (scene == null) return;
    instruction = checkedText(instruction, 1000);
    if (!state.connection.signedIn) throw Exception('chatgptRequired');

    final revised = await _planning(epoch).revise(scene, instruction);
    if (revised == null || !_current(epoch)) return;
    await _save(revised, epoch);
  });
  Future<void> redrawElement(int index, String instruction) =>
      _run((epoch) async {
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

        final asset = await _draw(epoch, scene, element, revision: instruction);
        if (asset == null || !_current(epoch)) return;
        await _save(state.document.replacingAsset(scene, index, asset), epoch);
      });
  Future<void> approveScene() => _run((epoch) async {
    final scene = state.scene;
    if (scene == null || !state.document.ready(scene)) return;
    for (final e in scene.elements.where((e) => !e.isText)) {
      final asset = state.document.assetFor(e)!;
      final art = await artworks.load(Graphic(svg: asset.svg));
      if (!_current(epoch)) return;
      validateStudioArtwork(art);
      await repository.approve(asset);
      if (!_current(epoch)) return;
    }
    await _save(
      state.document.copyWith(approved: {...state.document.approved, scene.id}),
      epoch,
    );
    if (!_current(epoch)) return;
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
    if (!_disposing && !isClosed) {
      emit(state.copyWith(message: 'Stopped. Completed drafts are saved.'));
    }
  }

  @override
  Future<void> close() async {
    _disposing = true;

    ++_epoch;
    await _account.close();
    await _inputWrite;
    return super.close();
  }
}
