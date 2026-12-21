import 'dart:ui';

import 'hand_profile.dart';

const _portrait = Size(840, 1080);
const _pencil = HandProfile(
  size: _portrait,
  cap: Offset(388, 580),
  clearance: 52,
  index: FingerRegion(Offset(232, 158), Offset(158, 65), Offset(143, 160)),
  thumb: FingerRegion(Offset(92, 293), Offset(46, 210), Offset(112, 174)),
  middle: FingerRegion(Offset(304, 209), Offset(263, 121), Offset(122, 149)),
  wrist: Offset(303, 565),
  arm: Offset(.32, .95),
);

const pencilProfiles = <String, HandProfile>{
  'Light-Skin': _pencil,
  'Dark-Skin': _pencil,
  'wheat-black-pencil-right-v1': _pencil,
  'Cartoon': HandProfile(
    size: _portrait,
    cap: Offset(461, 674),
    writingTip: Offset(8, 6),
    clearance: 66,
    index: FingerRegion(Offset(242, 158), Offset(170, 60), Offset(154, 148)),
    thumb: FingerRegion(Offset(126, 323), Offset(66, 223), Offset(115, 160)),
    middle: FingerRegion(Offset(335, 236), Offset(278, 120), Offset(142, 165)),
    wrist: Offset(324, 590),
    arm: Offset(.3, .954),
  ),
  'ScrapBook': HandProfile(
    size: _portrait,
    cap: Offset(441, 580),
    clearance: 58,
    index: FingerRegion(Offset(227, 137), Offset(165, 52), Offset(147, 151)),
    thumb: FingerRegion(Offset(127, 331), Offset(56, 225), Offset(115, 178)),
    middle: FingerRegion(Offset(324, 217), Offset(270, 120), Offset(134, 152)),
    wrist: Offset(359, 594),
    arm: Offset(.41, .91),
  ),
  'wheat-black-fineliner-right-v1': FinelinerProfile(
    index: FingerRegion(Offset(295, 207), Offset(221, 92), Offset(188, 210)),
    distal: FingerRegion(Offset(215, 87), Offset(131, 67), Offset(103, 80)),
    thumb: FingerRegion(Offset(125, 405), Offset(61, 239), Offset(127, 216)),
    middle: FingerRegion(Offset(380, 255), Offset(345, 161), Offset(137, 164)),
    wrist: Offset(380, 720),
  ),
};
