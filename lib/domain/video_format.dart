/// Exact time bases avoid rounding 29.97 to 30 during video/audio export.
enum VideoRate {
  ntsc24(24000, 1001, '23.976'),
  film(24, 1, '24'),
  pal(25, 1, '25'),
  ntsc30(30000, 1001, '29.97'),
  standard(30, 1, '30'),
  pal50(50, 1, '50'),
  ntsc60(60000, 1001, '59.94'),
  smooth(60, 1, '60');

  const VideoRate(this.numerator, this.denominator, this.label);
  final int numerator, denominator;
  final String label;
  double get fps => numerator / denominator;
  String get ffmpeg => '$numerator/$denominator';
}

enum MovCodec {
  lt('Apple ProRes 422 LT', 1, false),
  standard('Apple ProRes 422', 2, false),
  hq('Apple ProRes 422 HQ', 3, false),
  alpha('Apple ProRes 4444', 4, true),
  xq('Apple ProRes 4444 XQ', 5, true),
  uncompressed('Uncompressed 10-bit 4:2:2', -1, false);

  const MovCodec(this.label, this.profile, this.supportsAlpha);
  final String label;
  final int profile;
  final bool supportsAlpha;
}

class VideoPreset {
  const VideoPreset(this.name, this.width, this.height);
  final String name;
  final int width, height;
  static const all = [
    VideoPreset('YouTube / HD · 1080p', 1920, 1080),
    VideoPreset('YouTube / UHD · 4K', 3840, 2160),
    VideoPreset('Instagram / Facebook Reels · 9:16', 1080, 1920),
    VideoPreset('Instagram / Facebook Stories · 9:16', 1080, 1920),
    VideoPreset('WhatsApp Status · 9:16', 1080, 1920),
    VideoPreset('YouTube Shorts · 9:16', 1080, 1920),
    VideoPreset('Instagram / Facebook Feed · 4:5', 1080, 1350),
    VideoPreset('Square · 1:1', 1080, 1080),
    VideoPreset('HD · 720p', 1280, 720),
    VideoPreset('Cinema · 2K DCI', 2048, 1080),
    VideoPreset('Cinema · 4K DCI', 4096, 2160),
    VideoPreset('5K · 16:9', 5120, 2880),
    VideoPreset('UHD · 8K', 7680, 4320),
  ];
}

bool validTimecode(String value, VideoRate rate) {
  if (!RegExp(r'^\d{2}:\d{2}:\d{2}:\d{2}$').hasMatch(value)) return false;
  final parts = value.split(':').map(int.parse).toList();
  return parts[0] < 24 &&
      parts[1] < 60 &&
      parts[2] < 60 &&
      parts[3] < rate.fps.ceil();
}
