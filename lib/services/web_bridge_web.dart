import 'dart:js_interop';
import 'dart:typed_data';

// These talk to helpers defined in web/index.html (window.clipShot*).

@JS('clipShotOcr')
external JSPromise<JSString> _clipShotOcr(JSUint8Array bytes, JSString lang);

@JS('clipShotCapture')
external JSPromise<JSUint8Array?> _clipShotCapture();

@JS('clipShotDownload')
external void _clipShotDownload(JSUint8Array bytes, JSString name);

Future<String> webOcr(Uint8List png, String tesseractLang) async {
  final result = await _clipShotOcr(png.toJS, tesseractLang.toJS).toDart;
  return result.toDart;
}

/// Opens the browser's "choose what to share" picker and grabs one frame.
/// Returns null if the user dismissed it.
Future<Uint8List?> webCaptureScreen() async {
  try {
    final result = await _clipShotCapture().toDart;
    return result?.toDart;
  } catch (_) {
    return null; // permission denied / cancelled
  }
}

void webDownload(Uint8List bytes, String fileName) =>
    _clipShotDownload(bytes.toJS, fileName.toJS);
