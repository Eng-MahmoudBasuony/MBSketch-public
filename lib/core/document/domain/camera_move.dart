part of 'project.dart';

enum CameraEase { linear, easeIn, easeOut, easeInOut }

class CameraMove {
  CameraMove({
    Map<String, dynamic> sourceJson = const {},
    String? id,
    this.start = 0,
    this.end = 2,
    this.fromX = 480,
    this.fromY = 270,
    this.toX = 480,
    this.toY = 270,
    this.fromZoom = 1,
    this.toZoom = 1.5,
    this.ease = CameraEase.linear,
  }) : sourceJson = freezeSource(sourceJson),
       id = id ?? newId();
  final Map<String, dynamic> sourceJson;
  final String id;
  final double start, end, fromX, fromY, toX, toY, fromZoom, toZoom;
  final CameraEase ease;
  bool get enabled => sourceJson['FlutterFocusDisabled'] != true;
  Map<String, dynamic> toJson() => {
    ...sourceJson,
    'FlutterId': id,
    'StartTime': start,
    'EndTime': end,
    'StartFocusX': fromX,
    'StartFocusY': fromY,
    'EndFocusX': toX,
    'EndFocusY': toY,
    'StartZoom': fromZoom,
    'EndZoom': toZoom,
    'Easing': ease.index,
  };
  factory CameraMove.fromJson(Map<String, dynamic> j) => CameraMove(
    sourceJson: freezeSource(j),
    id: j['FlutterId'],
    start: number(j['StartTime']),
    end: number(j['EndTime'], 2),
    fromX: number(j['StartFocusX'], 480),
    fromY: number(j['StartFocusY'], 270),
    toX: number(j['EndFocusX'], 480),
    toY: number(j['EndFocusY'], 270),
    fromZoom: math.max(.01, number(j['StartZoom'], 1)),
    toZoom: math.max(.01, number(j['EndZoom'], 1)),
    ease: CameraEase.values[indexValue(j['Easing'], 4)],
  );
}
