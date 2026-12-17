part of 'scene_audio_dialog.dart';

mixin _SceneAudioActions on State<_SceneAudioDialog> {
  String? selected, applyError, editing;
  bool extendHold = false;
  void remove(SceneAudioClip clip) {
    if (widget.cubit.state.busy) return;
    final index = widget.cubit.state.clips.indexOf(clip);
    widget.cubit.remove(clip.id);
    final remaining = widget.cubit.state.clips;
    setState(() {
      selected = remaining.isEmpty
          ? null
          : remaining[index.clamp(0, remaining.length - 1)].id;
      applyError = null;
    });
  }

  Future<void> add() async {
    try {
      final sources = await widget.picker.pickAudioFiles();
      if (!mounted) return;
      await widget.cubit.add(sources);
      if (mounted && selected == null) {
        setState(() => selected = widget.cubit.state.clips.firstOrNull?.id);
      }
    } catch (_) {
      if (mounted) setState(() => applyError = 'Unable to import audio.');
    }
  }

  Future<void> replace(SceneAudioClip clip) async {
    try {
      final source = await widget.picker.pickAudioFile();
      if (!mounted || source == null) return;
      await widget.cubit.replace(clip.id, source);
      if (mounted) setState(() => selected = clip.id);
    } catch (_) {
      if (mounted) setState(() => applyError = 'Unable to import audio.');
    }
  }

  void edit(SceneAudioClip c, {double? start, double? end, double? volume}) {
    if (widget.cubit.state.busy) return;
    setState(() => applyError = null);
    widget.cubit.adjustClip(c, start: start, end: end, volume: volume);
  }

  void apply() {
    final error = widget.cubit.apply(
      sceneDuration: widget.sceneDuration,
      extendHold: extendHold,
    );
    if (error == null) {
      Navigator.pop(context);
    } else {
      setState(() => applyError = error);
    }
  }

  void select(String id, {bool trim = false}) => setState(() {
    selected = id;
    if (trim) editing = id;
  });
  void extend(bool? value) => setState(() {
    extendHold = value ?? false;
    applyError = null;
  });
}
