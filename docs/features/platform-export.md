# Platform delivery presets

Research reviewed on 2026-10-10. These are local export recommendations, not publishing integrations or guarantees of account eligibility.

| Destination | App delivery | Reference and scope |
| --- | --- | --- |
| YouTube video | 1920×1080, source frame rate, H.264 High, AAC stereo 48 kHz / 384 kbps | [Recommended encoding](https://support.google.com/youtube/answer/1722171). 8 Mbps through 30 fps, 12 Mbps above 30 fps, SDR BT.709. |
| YouTube Shorts | 1080×1920, same encoding as YouTube | [Three-minute Shorts](https://support.google.com/youtube/answer/15424877). More than 180 seconds is blocked rather than silently trimmed. |
| Instagram Reels | 1080×1920, at least 30 fps, AAC 128 kbps | [Official Meta sample](https://github.com/fbsamples/reels_publishing_apis/tree/main/insta_reels_publishing_api_sample). Sample API size/duration limits are not treated as universal native upload limits. Instagram Help was unavailable during research. |
| Facebook Reels | 1080×1920, at least 30 fps, AAC 128 kbps | [Meta announcement](https://about.fb.com/news/2025/06/making-it-easier-create-videos-facebook/). Native Reels no longer have the old orientation/duration restrictions; vertical output is an app recommendation. |
| TikTok | 1080×1920, source frame rate, AAC 192 kbps | [Media transfer guide](https://developers.tiktok.com/doc/content-posting-api-media-transfer-guide). MP4/H.264 recommended, 23–60 fps. Account/API upload limits are not universal native limits. Bitrate is an app recommendation. |

All platform output uses MP4, H.264, yuv420p, SDR BT.709 and stereo AAC 48 kHz. Meta/TikTok video bitrate follows the app's 8/12 Mbps recommendation. Source projects with transparency use general editing formats instead.

The catalogue contains delivery policy only. Pure delivery resolution binds an original aspect or a current approved output version, preserves explicit choices, and groups only identical compositions and encoding settings. The export-session Cubit owns temporary selection and preparation progress. EditorCubit retains ownership of saved output versions and history. The established renderer and encoders perform all export work.

Different aspects require review and approval through the existing output preparation editor. Preparation is reused by exact output dimensions; matching Instagram/Facebook deliveries share one file. Stale explicitly selected versions cannot silently fall back. Source artwork, audio, scene timing and existing versions are not changed by export. General MP4, MOV and PNG remain available under Editing and files.

Platform marks use locally bundled Simple Icons CC0 assets; see `assets/platforms/README.md`. Trademark ownership remains with each platform.
