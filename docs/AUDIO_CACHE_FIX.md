# Audio cache recovery — 0.7.8

Reported PathNotFoundException occurred while audioplayers 6.8.1 converted BytesSource to a temporary file without first creating the cache directory. AudioPlayback now stages embedded audio through a platform-specific source preparer. Native platforms create the app-owned directory recursively and keep a SHA-256 filename and recognized extension; web keeps BytesSource. A cache eviction is recovered on the next load from project data.

Regression tests start with a nonexistent nested cache, verify bytes/extension, remove staging and verify restoration. Playback cancellation tests wait for actual source-loading entry rather than assuming filesystem work completes in one microtask.

Native validation used tool/audio_playback_smoke.dart in an isolated, properly entitled macOS bundle. Real audioplayers playback reported durationMs=2000, positionMs=652, playing=true and paused=true after pause. This verifies native loading/playback progress; it is not a human listening or output-device volume assessment. Full suite: 148 tests passed, including real FFmpeg audio sample checks.
