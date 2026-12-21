part of 'timeline.dart';

class ScenePlan {
  ScenePlan(this.scene, this.graphics, this.duration, {this.orderedGraphics})
    : silhouette = null,
      _store = null,
      _entrance = null,
      cameraTimeline = CameraTimeline(scene.cameras);
  ScenePlan._compiled(
    this.scene,
    this.graphics,
    this.duration,
    this._store,
    this._entrance, {
    this.orderedGraphics,
    this.silhouette,
  }) : cameraTimeline = CameraTimeline(scene.cameras);
  final HandSilhouette? silhouette;
  final ArtworkStore? _store;
  final Entrance? _entrance;
  final List<GraphicPlan>? orderedGraphics;
  final CameraTimeline cameraTimeline;
  final Scene scene;
  final List<GraphicPlan> graphics;
  List<GraphicPlan>? _paintOrder;
  List<GraphicPlan> get paintOrder => _paintOrder ??=
      orderedGraphics ??
      List.unmodifiable(
        referencePaintOrder(
          graphics.map((g) => g.graphic).toList(),
          graphics.map((g) => g.artwork).toList(),
        ).map((i) => graphics[i]),
      );
  final double duration;
  static Future<ScenePlan> build(
    Scene scene,
    ProjectSettings settings,
    ArtworkStore store, {
    bool Function()? isCurrent,
    ScenePlan? previous,
  }) async {
    _checkBuild(isCurrent);
    if (store.isDisposed) throw StateError('Artwork store is closed');
    if (!identical(previous?._store, store) ||
        previous?._entrance != settings.entrance) {
      previous = null;
    }
    final graphics = <GraphicPlan>[];
    double cursor = 0;
    final visible = scene.graphics.where((g) => g.visible).toList();
    final reusable = _reusableLayer(previous, store);
    // Pipeline a small batch of independent SVG compilations. Preserve source
    // order and timing; never launch an entire large document at once.
    for (var offset = 0; offset < visible.length; offset += 4) {
      _checkBuild(isCurrent);
      final batch = visible.sublist(
        offset,
        math.min(offset + 4, visible.length),
      );
      final reused = batch.map(reusable).toList();
      final artwork = await Future.wait([
        for (var i = 0; i < batch.length; i++)
          reused[i] == null
              ? store.load(batch[i])
              : Future.value(reused[i]!.artwork),
      ]);
      _checkBuild(isCurrent);
      for (var index = 0; index < batch.length; index++) {
        final graphic = batch[index];
        final art = artwork[index];
        final previousGraphic = reused[index];
        final reuseInk =
            previousGraphic != null &&
            previousGraphic.graphic.svg == graphic.svg;
        final start = cursor + graphic.delay;
        final duration = math.max(
          settings.entrance == Entrance.handDrawn ? 0.0 : .1,
          graphic.duration,
        );
        final exitSettings = ElementExitSettings.of(graphic);
        final clock = VoiceClock.read(
          graphic.sourceJson[voiceClockKey],
          duration,
        );
        graphics.add(
          GraphicPlan(
            graphic,
            art,
            start,
            duration,
            voiceClock: clock,
            strokeLift: scene.sourceJson[strokeLiftKey] == true,
            objectColor: prepareObjectColor(
              graphic,
              art.size,
              clock?.active ?? duration,
              clock == null || settings.entrance != Entrance.handDrawn
                  ? null
                  : settings.videoRate.fps,
              graphics,
            ),
            pacing: graphic.sourceJson[penPacingKey] == true
                ? PenPacing.build(graphic, art)
                : null,
            exit: exitSettings != null
                ? ElementExitPlan(exitSettings, start + duration)
                : null,
            penAlignedReveal: reuseInk
                ? previousGraphic.penAlignedReveal
                : usesPenAlignedReveal(graphic.svg),
            centerlineInk: reuseInk
                ? previousGraphic.centerlineInk
                : CenterlineInk.parse(graphic.svg),
          ),
        );
        cursor = start + duration;
      }
    }
    for (final camera in scene.cameras) {
      cursor = math.max(cursor, camera.end);
    }
    prepareTransfers(
      graphics,
      settings,
      contact: scene.sourceJson[handContactKey] == true,
      natural: scene.sourceJson[naturalHandKey] == true,
    );
    if (scene.sourceJson[pixelGripKey] == true) {
      await prepareGripMasks(graphics, settings, store, isCurrent);
    }
    final silhouette = scene.sourceJson[silhouetteKey] == true
        ? await HandSilhouette.prepare(store, settings)
        : null;
    _checkBuild(isCurrent);
    if (store.isDisposed) throw const PlanBuildCancelled();
    final ordered = _resolvePaintOrder(graphics, visible, previous, isCurrent);
    return ScenePlan._compiled(
      scene,
      List.unmodifiable(graphics),
      cursor + scene.holdDuration,
      store,
      settings.entrance,
      orderedGraphics: ordered,
      silhouette: silhouette,
    );
  }
}
