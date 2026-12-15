part of 'reference_document.dart';

class ReferencePart {
  const ReferencePart({
    required this.id,
    required this.name,
    required this.crop,
    this.originalCrop,
    this.image,
    this.candidate,
    this.svg,
    this.svgCandidate,
    this.cutoutSource,
    this.contours = const [],
    this.automaticContours = false,
  });
  final String id, name;
  final Rect crop;
  final Rect? originalCrop;
  final String? cutoutSource;
  final List<List<Offset>> contours;
  final bool automaticContours;
  final String? image, candidate;
  final String? svg, svgCandidate;
  ReferencePart propose(String png) => ReferencePart(
    id: id,
    name: name,
    crop: crop,
    originalCrop: originalCrop,
    cutoutSource: cutoutSource,
    contours: contours,
    automaticContours: automaticContours,
    image: image,
    candidate: png,
    svg: svg,
    svgCandidate: svgCandidate,
  );
  ReferencePart accept() => ReferencePart(
    id: id,
    name: name,
    crop: crop,
    originalCrop: originalCrop,
    image: candidate ?? image,
  );
  ReferencePart proposeSvg(String value) => ReferencePart(
    id: id,
    name: name,
    crop: crop,
    originalCrop: originalCrop,
    cutoutSource: cutoutSource,
    contours: contours,
    automaticContours: automaticContours,
    image: image,
    candidate: candidate,
    svg: svg,
    svgCandidate: value,
  );
  ReferencePart acceptSvg() => ReferencePart(
    id: id,
    name: name,
    crop: crop,
    originalCrop: originalCrop,
    cutoutSource: cutoutSource,
    contours: contours,
    automaticContours: automaticContours,
    image: image,
    candidate: candidate,
    svg: svgCandidate ?? svg,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'crop': [crop.left, crop.top, crop.width, crop.height],
    if (originalCrop != null)
      'originalCrop': [
        originalCrop!.left,
        originalCrop!.top,
        originalCrop!.width,
        originalCrop!.height,
      ],
    'image': image,
    'candidate': candidate,
    if (cutoutSource != null) 'cutoutSource': cutoutSource,
    if (contours.isNotEmpty) 'contours': cutoutJson(contours),
    if (automaticContours) 'automaticContours': true,
    if (svg != null) 'svg': svg,
    if (svgCandidate != null) 'svgCandidate': svgCandidate,
  };
  factory ReferencePart.fromJson(Map<String, dynamic> j) => ReferencePart(
    id: j['id'] as String,
    name: j['name'] as String,
    crop: rasterCrop(j),
    originalCrop: j['originalCrop'] is List
        ? rasterCrop({'crop': j['originalCrop']})
        : null,
    image: j['image'] as String?,
    candidate: j['candidate'] as String?,
    svg: j['svg'] as String?,
    svgCandidate: j['svgCandidate'] as String?,
    cutoutSource: j['cutoutSource'] as String?,
    contours: readCutoutContours(j['contours']),
    automaticContours: j['automaticContours'] == true,
  );
}
