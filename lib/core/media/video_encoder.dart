export 'video_encoder_stub.dart'
    if (dart.library.io) 'video_encoder_io.dart'
    if (dart.library.js_interop) 'video_encoder_web.dart';
