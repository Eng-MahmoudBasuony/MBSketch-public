import 'mp4_encoding.dart';
import 'project.dart';

/// App delivery recommendations, distinct from account/API publishing limits.
class ExportDestination {
  const ExportDestination(
    this.id,
    this.title,
    this.brand,
    this.width,
    this.height,
    this.audioKbps,
    this.sourceUrl, {
    this.minimumFps = 23,
    this.maxSeconds,
    this.advice,
  });
  final String id, title, brand, sourceUrl;
  final int width, height, audioKbps, minimumFps;
  final double? maxSeconds;
  final String? advice;
  String get sizeKey => '$width:$height';
  VideoRate rate(ProjectSettings source) =>
      source.videoRate.fps < minimumFps ? VideoRate.standard : source.videoRate;
  Mp4Encoding encoding(ProjectSettings source) => Mp4Encoding(
    videoKbps: rate(source).fps > 30 ? 12000 : 8000,
    audioKbps: audioKbps,
  );
  static const all = [
    ExportDestination(
      'youtube',
      'YouTube video',
      'youtube',
      1920,
      1080,
      384,
      'https://support.google.com/youtube/answer/1722171',
    ),
    ExportDestination(
      'shorts',
      'YouTube Shorts',
      'youtube',
      1080,
      1920,
      384,
      'https://support.google.com/youtube/answer/15424877',
      maxSeconds: 180,
    ),
    ExportDestination(
      'instagram-reels',
      'Instagram Reels',
      'instagram',
      1080,
      1920,
      128,
      'https://github.com/fbsamples/reels_publishing_apis/tree/main/insta_reels_publishing_api_sample',
      minimumFps: 30,
      advice: 'Publishing limits depend on the account and upload method.',
    ),
    ExportDestination(
      'facebook-reels',
      'Facebook Reels',
      'facebook',
      1080,
      1920,
      128,
      'https://about.fb.com/news/2025/06/making-it-easier-create-videos-facebook/',
      minimumFps: 30,
    ),
    ExportDestination(
      'tiktok',
      'TikTok video',
      'tiktok',
      1080,
      1920,
      192,
      'https://developers.tiktok.com/doc/content-posting-api-media-transfer-guide',
      advice: 'Publishing limits depend on the account and upload method.',
    ),
  ];
}
