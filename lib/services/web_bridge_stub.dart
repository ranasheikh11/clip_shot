import 'dart:typed_data';

/// Non-web builds: these are never called (guarded by kIsWeb).
Future<String> webOcr(Uint8List png, String tesseractLang) =>
    throw UnsupportedError('Browser OCR is only available on the web.');

Future<Uint8List?> webCaptureScreen() =>
    throw UnsupportedError('Browser capture is only available on the web.');

void webDownload(Uint8List bytes, String fileName) =>
    throw UnsupportedError('Browser download is only available on the web.');
