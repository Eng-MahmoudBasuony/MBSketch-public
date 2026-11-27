export 'shaped_text_stub.dart'
    if (dart.library.io) 'shaped_text_native.dart'
    if (dart.library.js_interop) 'shaped_text_web.dart';
