import '../../script_studio/domain/studio_document.dart';
import 'director_protocol.dart';
import '../../design_profiles/domain/design_profile.dart';

class DirectorSession {
  DirectorSession({
    required this.projectId,
    this.profile,
    List<DirectorMessage> messages = const [],
  }) : messages = List.unmodifiable(messages);
  final String projectId;
  final DesignProfile? profile;
  DirectorSession withProfile(DesignProfile? value) =>
      DirectorSession(projectId: projectId, messages: messages, profile: value);
  final List<DirectorMessage> messages;
  DirectorSession append(DirectorMessage message) {
    final all = [...messages, message];
    return DirectorSession(
      projectId: projectId,
      profile: profile,
      messages: all
          .skip((all.length - directorMaxMessages).clamp(0, all.length))
          .toList(),
    );
  }

  List<DirectorMessage> get promptMessages {
    var characters = 0;
    final recent = <DirectorMessage>[];
    for (final message in messages.reversed) {
      if (characters + message.text.length > directorConversationBudget) break;
      recent.add(message);
      characters += message.text.length;
    }
    return List.unmodifiable(recent.reversed);
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    if (profile != null) 'designProfile': profile!.toJson(),
    'projectId': projectId,
    'messages': messages.map((m) => m.toJson()).toList(),
  };
  factory DirectorSession.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Invalid conversation');
    }
    return DirectorSession(
      projectId: checkedText(json['projectId'], 100),
      profile: json['designProfile'] == null
          ? null
          : DesignProfile.fromJson(json['designProfile']),
      messages: checkedList(
        json['messages'],
        directorMaxMessages,
      ).map((m) => DirectorMessage.fromJson(object(m))).toList(),
    );
  }
}
