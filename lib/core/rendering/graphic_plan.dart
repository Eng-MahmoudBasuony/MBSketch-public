part of 'timeline.dart';

const sketchHandKey = 'MBSketchSubjectHandV1';

class GraphicPlan {
  // Keep the same grip from first outline to last fill and across pen lifts.
  double handScale(double legacy) =>
      graphic.sourceJson[sketchHandKey] == true ? .72 : legacy;

  const GraphicPlan(
    this.graphic,
    this.artwork,
    this.start,
    this.duration, {
    this.strokeLift = false,
    this.contactInk,
    this.penAlignedReveal = false,
    this.centerlineInk,
    this.exit,
    this.pacing,
    this.voiceClock,
    this.objectColor,
    this.transfer,
    this.wrist,
  });
  final bool strokeLift;
  final InkMotion? contactInk;
  InkMotion? get motion {
    final ink = contactInk ?? artwork.writing ?? pacing?.motion;
    return strokeLift ? ink?.lifted : ink;
  }

  final PenTransfer? transfer;
  final WristMotion? wrist;
  GraphicPlan withMotion({
    PenTransfer? flight,
    WristMotion? wrist,
    InkMotion? contactInk,
  }) => GraphicPlan(
    graphic,
    artwork,
    start,
    duration,
    strokeLift: strokeLift,
    contactInk: contactInk ?? this.contactInk,
    penAlignedReveal: penAlignedReveal,
    centerlineInk: centerlineInk,
    exit: exit,
    pacing: pacing,
    voiceClock: voiceClock,
    objectColor: objectColor,
    transfer: flight ?? transfer,
    wrist: wrist ?? this.wrist,
  );

  final ObjectColor? objectColor;
  final VoiceClock? voiceClock;
  final PenPacing? pacing;
  final ElementExitPlan? exit;
  double get playbackEnd => exit?.end ?? start + duration;
  final bool penAlignedReveal;
  final CenterlineInk? centerlineInk;
  final Graphic graphic;
  final Artwork artwork;
  final double start, duration;
  double progress(double t) {
    if (duration <= 0) return t >= start ? 1 : 0;
    // Scene duration is accumulated from decimal delays and durations. Tiny
    // floating-point residue at that exact endpoint must still produce the
    // settled artwork, especially for the final exported frame.
    if (t >= start + duration - 1e-9) return 1;
    return voiceClock?.progress(t - start) ??
        ((t - start) / duration).clamp(0, 1);
  }
}

extension TransferLookup on Iterable<GraphicPlan> {
  ({WristPose wrist, JointPose? joints}) handAt(double time) {
    for (final plan in this) {
      if (plan.wrist != null && time >= plan.start && time < plan.playbackEnd) {
        final t = plan.voiceClock!.spokenAt(time - plan.start);
        return (wrist: plan.wrist!.at(t), joints: plan.wrist!.jointsAt(t));
      }
    }
    return (wrist: restingWrist, joints: null);
  }

  PenTransfer? activeTransfer(double time) {
    for (final plan in this) {
      final flight = plan.transfer;
      if (flight != null && time >= flight.start && time < flight.end) {
        return flight;
      }
    }
    return null;
  }
}

extension WritingTransfer on List<GraphicPlan> {
  double writingWeight(double t) {
    for (var i = 0; i < length; i++) {
      final layer = this[i];
      if (t < layer.start || t >= layer.start + layer.duration) continue;
      final from = layer.artwork.writing == null ? 0.0 : 1.0;
      final flight = layer.transfer;
      if (flight == null || t < flight.lift || i + 1 == length) {
        return from;
      }
      final to = this[i + 1].artwork.writing == null ? 0.0 : 1.0;
      final phase = (t - flight.lift) / (flight.end - flight.lift);
      return from + (to - from) * transferProgress(phase);
    }
    return 0;
  }
}
