import '../../../core/document/domain/project.dart';
import 'drawing_style.dart';

class InkStyle {
  const InkStyle(this.palette, this.width, this.board, this.bend);
  final List<String> palette;
  final double width, bend;
  final BoardBackground board;
}

extension ApplyInk on InkStyle {
  ProjectSettings apply(ProjectSettings settings) => settings.copyWith(
    board: 0,
    boardBackground: board,
    strokeWidth: width,
    strokeColor: 0xff000000 | int.parse(palette.first.substring(1), radix: 16),
  );
}

/// Stable IDs for conversational selection. Only new boards opt in.
enum VideoStyle implements InkStyle {
  technical('Technical Sketch', 'رسم هندسي', BoardBackground.graph, 2.5, [
    '#102443',
    '#087f84',
    '#DC592A',
  ]),
  classic('Classic Ink', 'قلم أسود', BoardBackground.board, 4, ['#202020']),
  doodle('Doodle', 'رسم حر', BoardBackground.cream, 5, [
    '#35285A',
    '#CD433A',
    '#007967',
  ], bend: .06),
  blueprint('Blueprint', 'مخطط أزرق', BoardBackground.blueprint, 2.5, [
    '#F3FBFF',
    '#63E2FF',
    '#FFE39C',
  ]),
  chalk('Chalkboard', 'سبورة طباشير', BoardBackground.chalk, 4.2, [
    '#FFFCE6',
    '#FFDF72',
    '#91EBDC',
  ], bend: .025),
  neon('Neon', 'نيون', BoardBackground.dark, 3.5, [
    '#AA9AFF',
    '#55F4CA',
    '#FF8FDB',
  ]),
  realistic('Realistic', 'واقعي', BoardBackground.quietPaper, 2.5, [
    '#182D47',
    '#16538B',
    '#9E5812',
  ], isReference: true),
  cartoon(
    'Cartoon',
    'كرتوني',
    BoardBackground.warmwhite,
    4.5,
    ['#292047', '#A63044', '#057368'],
    bend: .04,
    isReference: true,
  ),
  cinematic('Cinematic', 'سينمائي', BoardBackground.dark, 3, [
    '#86EFFF',
    '#FBC257',
    '#F395FF',
  ], isReference: true);

  const VideoStyle(
    this.title,
    this.arabic,
    this.board,
    this.width,
    this.palette, {
    this.bend = 0,
    this.isReference = false,
  });
  final String title, arabic;
  @override
  final BoardBackground board;
  @override
  final double width, bend;
  @override
  final List<String> palette;
  final bool isReference;

  static const galleryAsset = 'assets/automation/styles/gallery.png';
  String get asset => 'assets/automation/styles/$name.png';
  Map<String, dynamic> describe() => {
    'styleId': name,
    'sample': isReference ? 'bundled_ftp_image' : 'native_drawing',
    if (isReference) 'referenceId': name,
    'number': index + 1,
    'title': title,
    'ar': arabic,
    'background': board.name,
    'palette': palette,
    'strokeWidth': width,
  };

  static VideoStyle? resolve(Object? id) {
    if (id == null) return null;
    return values.where((s) => s.name == id).firstOrNull ??
        (throw const EditFailure('UNKNOWN_STYLE'));
  }
}
