import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
part 'export_choice_state.dart';

class ExportChoiceCubit extends Cubit<ExportChoiceState> {
  ExportChoiceCubit(
    Set<String> formats, {
    String? initialFormat,
    this.availability,
  }) : available = Set.unmodifiable(formats),
       super(
         ExportChoiceState(
           initialFormat != null && formats.contains(initialFormat)
               ? initialFormat
               : formats.first,
         ),
       );
  factory ExportChoiceCubit.forSettings(
    ProjectSettings settings, {
    required bool mp4,
    required bool proRes,
    String? initialFormat,
  }) {
    final availability = ExportFormatAvailability(
      settings: settings,
      mp4: mp4,
      proRes: proRes,
    );
    return ExportChoiceCubit(
      availability.formats,
      initialFormat: initialFormat,
      availability: availability,
    );
  }
  final ExportFormatAvailability? availability;
  final Set<String> available;
  void select(String format) {
    if (available.contains(format)) emit(state.copyWith(format: format));
  }
}

enum ExportFormatIssue { transparency, alphaCodec, platform }

class ExportFormatAvailability {
  ExportFormatAvailability({
    required ProjectSettings settings,
    required bool mp4,
    required bool proRes,
  }) : mp4Issue = settings.isTransparent
           ? ExportFormatIssue.transparency
           : !mp4
           ? ExportFormatIssue.platform
           : null,
       movIssue = settings.isTransparent && !settings.movCodec.supportsAlpha
           ? ExportFormatIssue.alphaCodec
           : !proRes
           ? ExportFormatIssue.platform
           : null,
       formats = Set.unmodifiable({
         if (settings.isTransparent &&
             proRes &&
             settings.movCodec.supportsAlpha)
           'mov',
         if (mp4 && !settings.isTransparent) 'mp4',
         if (proRes &&
             (!settings.isTransparent || settings.movCodec.supportsAlpha))
           'mov',
         'zip',
       });
  final ExportFormatIssue? mp4Issue, movIssue;
  final Set<String> formats;
}
