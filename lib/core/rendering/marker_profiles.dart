import 'dart:ui';

import 'hand_profile.dart';

/// Side grips share the same camera angle, with different finger lengths.
HandProfile _side(
  Offset cap,
  double clearance,
  Offset index,
  Offset thumb,
  Offset middle,
  Offset wrist,
) => HandProfile(
  cap: cap,
  clearance: clearance,
  index: FingerRegion(
    index + const Offset(105, -67),
    index,
    const Offset(163, 149),
  ),
  thumb: FingerRegion(
    thumb + const Offset(130, 25),
    thumb,
    const Offset(205, 139),
  ),
  middle: FingerRegion(
    middle + const Offset(35, -95),
    middle,
    const Offset(141, 131),
  ),
  wrist: wrist,
  arm: const Offset(.8, .6),
);

final markerProfiles = <String, HandProfile>{
  'fineliner-light-right-v1': _side(
    const Offset(682, 57),
    59,
    const Offset(400, 263),
    const Offset(452, 471),
    const Offset(472, 564),
    const Offset(863, 568),
  ),
  'marker-blue-right-v1': _side(
    const Offset(746, 112),
    62,
    const Offset(474, 292),
    const Offset(525, 483),
    const Offset(534, 588),
    const Offset(929, 569),
  ),
  'marker-dark-right-v1': _side(
    const Offset(633, 100),
    64,
    const Offset(352, 333),
    const Offset(400, 544),
    const Offset(431, 648),
    const Offset(822, 647),
  ),
  'technical-pen-wheat-right-v1': _side(
    const Offset(716, 31),
    56,
    const Offset(354, 186),
    const Offset(423, 392),
    const Offset(444, 499),
    const Offset(831, 488),
  ),
  'front-black-marker-right-v1': const HandProfile(
    cap: Offset(699, 444),
    clearance: 98,
    index: FingerRegion(Offset(838, 292), Offset(821, 127), Offset(152, 202)),
    thumb: FingerRegion(Offset(577, 535), Offset(509, 372), Offset(158, 231)),
    middle: FingerRegion(Offset(936, 450), Offset(918, 308), Offset(150, 175)),
    wrist: Offset(807, 729),
  ),
  'hand-writing-marker': const HandProfile(
    cap: Offset(854, 480),
    gain: .68,
    clearance: 76,
    index: FingerRegion(Offset(723, 229), Offset(574, 112), Offset(201, 153)),
    thumb: FingerRegion(Offset(522, 478), Offset(429, 351), Offset(178, 184)),
    middle: FingerRegion(Offset(866, 333), Offset(795, 221), Offset(162, 174)),
    wrist: Offset(920, 625),
    arm: Offset(.73, .68),
  ),
  'ink-pen-wheat-right-v2': const HandProfile(
    cap: Offset(939, 364),
    clearance: 54,
    index: FingerRegion(Offset(818, 155), Offset(748, 76), Offset(131, 118)),
    thumb: FingerRegion(Offset(744, 339), Offset(661, 213), Offset(125, 149)),
    middle: FingerRegion(Offset(678, 217), Offset(605, 267), Offset(94, 110)),
    wrist: Offset(819, 510),
    arm: Offset(.19, .98),
  ),
};
