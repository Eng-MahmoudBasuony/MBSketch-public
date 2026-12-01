import 'dart:ui' as ui;

/// Borrowed startup images. Creation, retry and disposal stay with the owner.
abstract interface class StartupArtwork {
  ui.Image? get paper;
  ui.Image? get logo;
  ui.Image? get stroke;
  ui.Image? get pencil;
  ui.Image? get caption;
  bool get isReady;
}
