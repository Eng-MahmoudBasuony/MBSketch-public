import 'dart:convert';
import 'dart:typed_data';

import '../../design_profiles/domain/design_profile.dart';
import 'reference_document.dart';

/// Edits return a new draft. The session alone decides when to persist it.
extension ReferenceDraftEdits on ReferenceDocument {
  ReferenceDocument clearUnapproved() => copyWith(
    script: '',
    boards: boards.where((board) => board.approved).toList(),
  );

  ReferenceDocument withProfile(DesignProfile source) {
    final snapshot = DesignProfile.fromJson(source.toJson());
    if (snapshot.references.isEmpty) {
      throw const FormatException(
        'Add reference images to this profile before using it for image generation.',
      );
    }
    return copyWith(
      profile: snapshot,
      reference: base64Encode(snapshot.references.first.png),
      referenceName: snapshot.name,
      technicalStyle: false,
    );
  }

  ReferenceDocument withReference(String name, Uint8List png) => copyWith(
    reference: base64Encode(png),
    referenceName: name,
    clearProfile: true,
  );

  ReferenceDocument withTransition(int transition) {
    if (!_validTransition(transition)) {
      throw const FormatException('Invalid transition');
    }
    return copyWith(sceneTransition: transition);
  }

  ReferenceDocument appendScene(String brief, {required int transition}) {
    final text = brief.trim();
    if (!_validTransition(transition) ||
        reference == null ||
        text.isEmpty ||
        brief.length > 5000) {
      throw const FormatException('Scene brief required');
    }
    final board = ReferenceBoard(
      profile: profile,
      title: text.length > 80 ? text.substring(0, 80) : text,
      prompt: text,
      sourceScript: text,
    );
    return copyWith(sceneTransition: transition, boards: [...boards, board]);
  }

  static bool _validTransition(int value) => value >= 0 && value <= 3;
}
