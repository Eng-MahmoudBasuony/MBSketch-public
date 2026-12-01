/// Export-only encoding policy. General MP4 keeps its established defaults.
class Mp4Encoding {
  const Mp4Encoding({required this.videoKbps, required this.audioKbps});
  final int videoKbps, audioKbps;
  String get key => '$videoKbps:$audioKbps';
  List<String> videoArguments(double fps) => [
    // Explicit codec VUI keeps transfer and primaries in the H.264 bitstream.
    '-x264-params',
    'colorprim=bt709:transfer=bt709:colormatrix=bt709',
    '-profile:v',
    'high',
    '-b:v',
    '${videoKbps}k',
    '-maxrate',
    '${videoKbps}k',
    '-bufsize',
    '${videoKbps * 2}k',
    '-g',
    '${(fps / 2).round().clamp(1, 120)}',
    '-bf',
    '2',
    '-flags',
    '+cgop',
    '-sc_threshold',
    '0',
    '-vf',
    // Match frame metadata to the conversion and codec VUI. Recent FFmpeg
    // muxers take the MP4 colr values from the filter graph, not codec flags.
    'scale=out_color_matrix=bt709:out_range=tv,'
        'setparams=range=limited:color_primaries=bt709:color_trc=bt709:colorspace=bt709',
    '-color_primaries',
    'bt709',
    '-color_trc',
    'bt709',
    '-colorspace',
    'bt709',
    '-color_range',
    'tv',
  ];
}
