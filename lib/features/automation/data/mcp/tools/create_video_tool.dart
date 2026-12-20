import '../../../../../core/document/domain/pen_ink.dart';

import 'package:mcp_dart/mcp_dart.dart';

import '../../../domain/editor_edits.dart';
import '../../../domain/editor_grant.dart';
import '../../../domain/video_storyboard.dart';
import '../../../domain/brand_style.dart';
import '../../../domain/video_style.dart';
import '../../../domain/narration/narrate_storyboard.dart';
import '../../../domain/narration/video_script.dart';
import '../../production/local_speech.dart';
import 'script_schema.dart';
import 'storyboard_schema.dart';
import 'brand_tools.dart';
import 'style_gallery.dart';
import 'reference_assets.dart';
import 'tool_response.dart';
import 'tool_schema.dart';

void registerVideoCreation(McpServer server, EditorGrant grant) {
  final scene = closedSchema({
    'name': JsonSchema.string(maxLength: 80),
    'zoom': JsonSchema.number(minimum: 1, maximum: 1.25),
    'hold': JsonSchema.number(minimum: 0, maximum: 10),
    'layers': JsonSchema.array(
      items: storyboardLayerSchema(),
      minItems: 1,
      maxItems: VideoStoryboard.maxLayers,
    ),
  });
  server.registerTool(
    'create_video',
    description:
        'Compose a prompt into ordered editable scenes in an empty project only. '
        'Use fresh context canvas units for in-bounds layer boxes. Text value up to 120 characters, height 12–150. '
        'Path value is local absolute M L Q C Z with spaces between every token and unsigned decimal coordinates. '
        'For a directed drawing use kind sketch with penInk. Each sketch is one named object (value) with 1-6 ordered strokes (one M per path), and fills (array of path and color objects). Use local coordinates and exact RGB colors. Finish each subject before drawing connectors using path layers. '
        'Layers draw sequentially for seconds. Each scene zooms out to 1 during its first layer, then holds after drawing. '
        'Optional styleId from list_drawing_styles applies its board, strokes and palette in order of distinct input colors. '
        'Optional penInk enables retained pressure on hand-drawn writing and paths. Use style classic, pencil, marker, ballpoint or brush with integer strength 0–100. '
        'Brand requires styleId for background and bend. Override palette and strokeWidth, save direction and staged references as design profile. For hand-drawn artwork use kind illustration with penInk and enough time for editable outlines followed by progressive color. Reserve kind reference for unchanged still images. Both embed one staged imageId or bundled FTP referenceId once. Use referenceId as value, a 16:9 box and #000000 for ignored color. '
        'Style alone does not generate images. Only embed a reference when requested. '
        'For a narrated video write the script and pass narration with title, voice (Majed for Arabic or Samantha for English) and scenes. Each scene is an array of spoken lines. Each line owns the next layers in order. Counts must cover every layer exactly. Up to 24 lines and 2400 characters total. Local macOS voice and automatic speech timing. After applied use export_video with proposalId. '
        'Set autoDirection true for continuous diagrams to carry identical sketches and paths across adjacent scenes and animate narrated file transfers between Laptop and Server sketches. '
        'One approval and Undo for all scenes. Does not save or export.',
    annotations: writeHints,
    inputSchema: JsonSchema.object(
      required: ['snapshotId', 'scenes'],
      additionalProperties: false,
      properties: {
        'autoDirection': JsonSchema.boolean(),
        'styleId': styleIdSchema(),
        'penInk': closedSchema({
          'style': JsonSchema.string(
            enumValues: PenStyle.values.map((p) => p.name).toList(),
          ),
          'strength': JsonSchema.integer(minimum: 0, maximum: 100),
        }),
        'brand': brandSchema(),
        'narration': scriptSchema(),
        'snapshotId': JsonSchema.string(),
        'scenes': JsonSchema.array(
          items: scene,
          minItems: 1,
          maxItems: VideoStoryboard.maxScenes,
        ),
      },
    ),
    callback: (args, extra) async {
      final id = args['snapshotId'];
      if (id is! String ||
          args['scenes'] is! List ||
          (args.containsKey('autoDirection') &&
              args['autoDirection'] is! bool) ||
          args.keys.any(
            (key) => !const {
              'autoDirection',
              'snapshotId',
              'scenes',
              'styleId',
              'penInk',
              'brand',
              'narration',
            }.contains(key),
          ) ||
          (args.containsKey('styleId') && args['styleId'] is! String)) {
        return invalidArguments();
      }
      try {
        final images = grant.styleImages;
        final brand = args.containsKey('brand')
            ? BrandStyle.parse(
                VideoStyle.resolve(args['styleId']),
                args['brand'],
                images.lookup,
              )
            : null;
        final result = await grant.createVideo(
          id,
          await resolveReferences(args['scenes'] as List, images: images),
          autoDirection: args['autoDirection'] == true,
          brand: brand,
          narration: args.containsKey('narration')
              ? NarrateStoryboard(
                  VideoScript.parse(args['narration'], args['scenes'] as List),
                  localSpeech,
                )
              : null,
          penInk: args.containsKey('penInk') ? _penInk(args['penInk']) : null,
          styleId: args['styleId'] as String?,
          cancelled: () => extra.signal.aborted,
        );
        return CallToolResult.fromStructuredContent(result);
      } on ReadFailure catch (e) {
        return readError(e);
      } on EditFailure catch (e) {
        return toolError(e.code);
      } catch (_) {
        return toolError('EDIT_FAILED');
      }
    },
  );
}

PenInk _penInk(Object? value) {
  if (value is Map && value.length == 2 && value['strength'] is int) {
    final ink = decodePenInk(value);
    if (ink.style.name == value['style'] && ink.strength == value['strength']) {
      return ink;
    }
  }
  throw const EditFailure('INVALID_PEN_INK');
}
