import '../../../core/document/domain/project.dart';

/// The preview and committed result replace artwork through the same path.
/// Scene identity, timing, geometry, grouping and unrelated source data survive.
Scene replaceCompletedArtwork(Scene scene, Map<String, Graphic> replacements) =>
    scene.copyWith(
      graphics: [
        for (final graphic in scene.graphics)
          if (replacements[graphic.id] case final replacement?)
            graphic.copyWith(
              svg: replacement.svg,
              sourceJson: {
                ...graphic.sourceJson,
                'FlutterReferenceSource':
                    replacement.sourceJson['FlutterReferenceSource'],
              },
            )
          else
            graphic,
      ],
    );
