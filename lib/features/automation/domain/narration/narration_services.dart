import '../../../../core/rendering/timeline.dart';
import '../tracing/trace_part.dart';
import '../../../scene_sync/domain/contracts/speech_engine.dart';
import '../../../scene_sync/domain/sync_document.dart';

typedef Target = ({String id, int stroke});
typedef VisualMatcher = Future<Map<Target, int>> Function(
  List<GraphicPlan> layers,
  List<SpeechWord> words,
  bool Function() current,
);

final class NarrationServices {
  const NarrationServices({this.speech, this.match, this.separate});
  final SpeechTimingEngine Function()? speech;
  final VisualMatcher? match;
  final SeparateObjects? separate;
}
