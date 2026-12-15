import 'dart:convert';
import 'dart:typed_data';

import '../../../design_profiles/domain/design_profile.dart';
import '../../../script_studio/domain/studio_document.dart';
import '../contracts/director_tools.dart';
import '../director_images.dart';
import '../director_reference.dart';
import '../director_session.dart';
import 'director_session_writer.dart';

typedef DirectorStyleUpdate = ({
  DirectorSession session,
  List<DirectorReference> references,
});

/// A profile and a manual style image are mutually exclusive. Persist the
/// profile change before publishing either new input to the host.
final class DirectorStyleSelection {
  const DirectorStyleSelection(this.tools, this.writer, this.publish);

  final DirectorTools tools;
  final DirectorSessionWriter writer;
  final void Function(DirectorStyleUpdate) publish;

  DirectorSession? changeProfile(
    DirectorSession session,
    DesignProfile? profile,
  ) {
    final snapshot = profile == null
        ? null
        : DesignProfile.fromJson(profile.toJson());
    if (jsonEncode(snapshot?.toJson()) ==
        jsonEncode(session.profile?.toJson())) {
      return null;
    }
    return session.withProfile(snapshot);
  }

  Future<void> applyProfile(
    DirectorSession session,
    List<DirectorReference> references,
    bool Function() active,
  ) async {
    await writer.save(session);
    if (!active()) return;
    final profile = session.profile;
    (tools as DirectorDesignProfileTools).setDesignProfile(profile);
    final refs = profile == null
        ? references
        : references.where((r) => r.role != DirectorImageRole.style).toList();
    setReferences(refs);
    publish((session: session, references: refs));
  }

  Future<void> attach({
    required DirectorSession session,
    required List<DirectorReference> references,
    required DirectorImageRole role,
    required String name,
    required Uint8List bytes,
    required bool Function() active,
  }) async {
    final image = await const DirectorImages().normalize(
      role,
      checkedText(name, 200),
      bytes,
    );
    if (!active()) return;
    final refs = [
      for (final ref in references)
        if (ref.role != role) ref,
      image,
    ];
    if (role == DirectorImageRole.style && session.profile != null) {
      session = session.withProfile(null);
      await writer.save(session);
      if (!active()) return;
      if (tools case DirectorDesignProfileTools host) {
        host.setDesignProfile(null);
      }
    }
    setReferences(refs);
    publish((session: session, references: refs));
  }

  void setReferences(List<DirectorReference> references) {
    if (tools case DirectorReferenceTools host) host.setReferences(references);
  }
}
