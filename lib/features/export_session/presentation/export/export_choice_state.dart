part of 'export_choice_cubit.dart';

class ExportChoiceState {
  const ExportChoiceState(this.format);
  final String format;
  ExportChoiceState copyWith({String? format}) =>
      ExportChoiceState(format ?? this.format);
}
