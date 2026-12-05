import 'package:flutter/material.dart';

import '../../../../app/lifecycle/application_exit_review.dart';
import '../../../../app/lifecycle/native_command_scope_cubit.dart';
import '../../../../core/media/application/audio_file_reader.dart';
import '../../../library/application/library_cubit.dart';
import '../../../../core/document/domain/project.dart';

bool get nativeVideoWorkspaceSupported => false;
Future<void> openNativeVideoWorkspace(
  BuildContext context, {
  required LibraryCubit library,
  required List<Map<String, dynamic>> catalog,
  required AudioFileReader audioReader,
  required Future<SceneAudioFile?> Function() pickAudio,
  Future<String?> Function()? importCustomHand,
  Future<Graphic> Function(Map<String, dynamic>)? readBuiltIn,
  required RegisterWorkspaceExitReview registerAppExit,
  required RegisterNativeCommandScope registerNativeCommands,
}) async {}
