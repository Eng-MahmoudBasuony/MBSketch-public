import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/media/application/waveform_cubit.dart';
import '../../../../../core/rendering/waveform.dart';
import '../../../../../core/rendering/audio_timeline.dart';

class AudioWaveform extends StatefulWidget {
  const AudioWaveform({
    super.key,
    required this.region,
    required this.repository,
    this.color,
  });
  final AudioRegion region;
  final Color? color;
  final WaveformRepository repository;
  @override
  State<AudioWaveform> createState() => _AudioWaveformState();
}

class _AudioWaveformState extends State<AudioWaveform> {
  late WaveformCubit cubit = WaveformCubit(widget.repository)
    ..load(widget.region.clip.data);
  @override
  void didUpdateWidget(AudioWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository)) {
      cubit.close();
      cubit = WaveformCubit(widget.repository)..load(widget.region.clip.data);
    } else if (oldWidget.region.clip.data != widget.region.clip.data) {
      cubit.load(widget.region.clip.data);
    }
  }

  @override
  void dispose() {
    cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<WaveformCubit, WaveformState>(
        bloc: cubit,
        builder: (context, state) => IgnorePointer(
          child: state.waveform == null
              ? const SizedBox.shrink()
              : RepaintBoundary(
                  child: CustomPaint(
                    painter: _WavePainter(
                      state.waveform!,
                      widget.region,
                      widget.color ??
                          Theme.of(context).colorScheme.primary
                              .withValues(alpha: .38),
                    ),
                    size: Size.infinite,
                  ),
                ),
        ),
      );
}

class _WavePainter extends CustomPainter {
  const _WavePainter(this.waveform, this.region, this.color);
  final Waveform waveform;
  final AudioRegion region;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    final columns = math.min(2000, size.width.ceil());
    for (var i = 0; i < columns; i++) {
      final source = region.sourceTime(
        region.start + i / columns * region.duration,
        naturalDuration: waveform.duration,
      );
      if (source == null) continue;
      final amplitude =
          waveform.at(source) *
          region.clip.volume.clamp(0, 1) *
          size.height /
          2;
      final x = i / columns * size.width;
      canvas.drawLine(
        Offset(x, size.height / 2 - amplitude),
        Offset(x, size.height / 2 + amplitude),
        paint,
      );
    }
  }

  // Absolute start cancels in sourceTime(start + localOffset). Drawing windows
  // affect playback gain, not this established source-peak visualization.
  @override
  bool shouldRepaint(_WavePainter old) =>
      old.waveform != waveform ||
      old.region.clip != region.clip ||
      old.region.duration != region.duration ||
      old.region.loop != region.loop ||
      old.color != color;
}
