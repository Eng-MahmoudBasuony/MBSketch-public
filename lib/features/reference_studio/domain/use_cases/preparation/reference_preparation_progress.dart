enum ReferencePreparationStage { separating, converting }

/// Transient progress belongs to the operation, never to saved project data.
class ReferencePreparationProgress {
  const ReferencePreparationProgress(
    this.scene,
    this.total,
    this.stage, {
    this.element = 0,
    this.elements = 0,
  });
  final int scene, total, element, elements;
  final ReferencePreparationStage stage;
}
