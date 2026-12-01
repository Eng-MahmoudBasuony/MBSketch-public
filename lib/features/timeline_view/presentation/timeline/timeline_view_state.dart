part of 'timeline_view_cubit.dart';

class TimelineViewState {
  const TimelineViewState({
    this.start = 0,
    this.span = 30,
    this.total = 30,
    this.fit = TimelineFit.project,
  });
  final double start, span, total;
  final TimelineFit fit;
  double get end => start + span;
  TimelineViewState copyWith({
    double? start,
    double? span,
    double? total,
    TimelineFit? fit,
  }) => TimelineViewState(
    start: start ?? this.start,
    span: span ?? this.span,
    total: total ?? this.total,
    fit: fit ?? this.fit,
  );
  @override
  bool operator ==(Object other) =>
      other is TimelineViewState &&
      start == other.start &&
      span == other.span &&
      total == other.total &&
      fit == other.fit;
  @override
  int get hashCode => Object.hash(start, span, total, fit);
}
