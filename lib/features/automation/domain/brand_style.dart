import '../../../core/document/domain/project.dart';
import '../../design_profiles/domain/design_profile.dart';
import '../../design_profiles/domain/project_design_profiles.dart';
import 'drawing_style.dart';
import 'video_style.dart';

/// One reusable project snapshot. Reference images guide generation and stay
/// off the canvas unless independently placed as artwork.
final class BrandStyle extends InkStyle {
  BrandStyle._(this.base, this.profile, List<String> palette, double width)
    : super(palette, width, base.board, base.bend);

  final VideoStyle base;
  final DesignProfile profile;
  static const invalid = EditFailure('INVALID_BRAND');

  factory BrandStyle.parse(
    VideoStyle? base,
    Object? raw,
    DesignReference Function(String) lookup,
  ) {
    if (base == null || raw is! Map || raw.length != 5) throw invalid;
    final colors = raw['palette'], width = raw['strokeWidth'];
    final name = raw['name'], direction = raw['direction'];
    final ids = raw['references'];
    if (name is! String ||
        direction is! String ||
        direction.trim().isEmpty ||
        colors is! List ||
        colors.isEmpty ||
        colors.length > 6 ||
        colors.any(
          (c) => c is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(c),
        ) ||
        width is! num ||
        !width.isFinite ||
        width < 1 ||
        width > 12 ||
        ids is! List ||
        ids.length > designReferenceLimit ||
        ids.any((id) => id is! String)) {
      throw invalid;
    }
    try {
      final profile = DesignProfile(
        id: 'mcp-${base.name}',
        name: name,
        direction: direction,
        references: ids.cast<String>().map(lookup),
      );
      return BrandStyle._(
        base,
        profile,
        List.unmodifiable(colors),
        width.toDouble(),
      );
    } on FormatException {
      throw invalid;
    }
  }

  Map<String, dynamic> get description => {
    'styleId': base.name,
    'name': profile.name,
    'direction': profile.direction,
    'palette': palette,
    'strokeWidth': width,
    'references': [for (final ref in profile.references) ref.digest],
  };

  DoodleProject embed(DoodleProject project) {
    final scenes = [
      for (final scene in project.scenes)
        scene.copyWith(
          sourceJson: {
            ...scene.sourceJson,
            'MBSketchStudio': {
              if (scene.sourceJson['MBSketchStudio'] case final Map previous)
                ...previous.cast<String, dynamic>(),
              'designProfile': profile.toJson(),
              'brandInk': {
                'styleId': base.name,
                'palette': palette,
                'strokeWidth': width,
              },
            },
          },
        ),
    ];
    return embedSceneDesignProfiles(project, scenes);
  }

  static BrandStyle? read(DoodleProject project, Scene scene) {
    final studio = scene.sourceJson['MBSketchStudio'];
    if (studio is! Map || studio['brandInk'] is! Map) return null;
    final ink = studio['brandInk'] as Map;
    final profile = sceneDesignProfile(project, scene);
    if (profile == null) throw invalid;
    return BrandStyle.parse(VideoStyle.resolve(ink['styleId']), {
      'name': profile.name,
      'direction': profile.direction,
      'palette': ink['palette'],
      'strokeWidth': ink['strokeWidth'],
      'references': [for (final ref in profile.references) ref.digest],
    }, (id) => profile.references.firstWhere((ref) => ref.digest == id));
  }
}
