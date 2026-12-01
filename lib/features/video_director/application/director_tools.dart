import 'dart:typed_data';

import '../../design_profiles/domain/design_profile.dart';

import '../../../core/media/application/audio_file_reader.dart';
import '../domain/director_recording.dart';
import '../domain/director_project_audio.dart';
import '../domain/director_protocol.dart';
import '../domain/director_reference.dart';

class DirectorToolResult {
  const DirectorToolResult(this.data, {this.image});
  final Map<String, dynamic> data;
  final Uint8List? image;
}

/// Replaceable host boundary: controller owns the conversation, while the host
/// owns documents, rendering, native dialogs, audio and their lifetimes.
abstract interface class DirectorTools {
  Map<String, dynamic> context();
  Object captureVersion();
  bool isCurrent(Object version);
  Future<DirectorToolResult> execute(
    DirectorCommand command,
    Object version,
    bool Function() active,
    void Function(String) progress,
  );
  Future<void> cancel();
}

abstract interface class DirectorRecordingTools {
  Future<bool> speechReady();
  Future<void> prepareSpeech(void Function(double) progress);
  Future<DirectorRecording> attachRecording(
    SceneAudioFile file,
    bool Function() active,
  );
  void removeRecording();
}

abstract interface class DirectorReferenceTools {
  void setReferences(List<DirectorReference> references);
  void setEditScope(DirectorEditScope scope);
  Future<Uint8List> currentSceneImage();
}

/// Human source material travels separately from model-authored commands. Hosts
/// that validate exact code can opt in without widening unrelated tool clients.
abstract interface class DirectorSourceMaterialTools {
  void setSourceMaterial(String material);
}

abstract interface class DirectorProjectAudioTools {
  Future<List<DirectorProjectAudioScene>> projectAudio(bool Function() active);
  Future<List<DirectorProjectNarration>> attachProjectAudio(
    Set<String> sceneIds,
    bool Function() active,
  );
}

/// Exact operation binding, hashed locally; never included in model prompts.
abstract interface class DirectorSpendContextTools {
  Map<String, Object?> spendingInput();
}

/// Optional next-generation style context; changing it must never edit artwork.
abstract interface class DirectorDesignProfileTools {
  void setDesignProfile(DesignProfile? profile);
}
