part of 'renderer.dart';

extension _InkFrame on DoodleRenderer {
  Future<ui.Image> _frame(
    ProjectPlan plan,
    double t, {
    double? scale,
    bool hideHand = false,
    ExportSample? exportSample,
  }) async {
    final size = scale == null
        ? plan.project.settings.outputSize
        : plan.project.settings.size * scale;
    final recorder = ui.PictureRecorder();
    paintProject(
      Canvas(recorder),
      size,
      plan,
      t,
      hideHand: hideHand,
      exportSample: exportSample,
      usePreviewCache: false,
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(size.width.round(), size.height.round());
    } finally {
      picture.dispose();
    }
  }
}
