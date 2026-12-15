import '../../features/output_variants/presentation/output_editor/output_preparation_session.dart';
import '../../features/script_studio/data/studio_ai.dart';

Future<OutputPreparationSession> createOutputSession() async =>
    OutputPreparationSession(await createStudioAi());
