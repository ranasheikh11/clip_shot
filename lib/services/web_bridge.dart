// Picks the real browser implementation on the web and a stub everywhere else,
// so desktop builds never see dart:js_interop and web builds never see dart:ffi.
export 'web_bridge_stub.dart' if (dart.library.js_interop) 'web_bridge_web.dart';
