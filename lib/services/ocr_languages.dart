/// Languages the user can pick for text recognition. Each engine names the
/// same language differently, so we keep one tag per engine (null = the engine
/// doesn't offer it).
class OcrLanguage {
  const OcrLanguage(this.id, this.label, {this.vision, this.tesseract, this.windows});

  final String id;
  final String label;
  final String? vision; // Apple Vision
  final String? tesseract; // Tesseract / Tesseract.js
  final String? windows; // Windows.Media.Ocr (BCP-47)

  static const auto = OcrLanguage('auto', 'Detect automatically', tesseract: 'eng');

  static const all = <OcrLanguage>[
    auto,
    OcrLanguage('en', 'English', vision: 'en-US', tesseract: 'eng', windows: 'en-US'),
    OcrLanguage('es', 'Spanish', vision: 'es-ES', tesseract: 'spa', windows: 'es'),
    OcrLanguage('fr', 'French', vision: 'fr-FR', tesseract: 'fra', windows: 'fr'),
    OcrLanguage('de', 'German', vision: 'de-DE', tesseract: 'deu', windows: 'de'),
    OcrLanguage('it', 'Italian', vision: 'it-IT', tesseract: 'ita', windows: 'it'),
    OcrLanguage('pt', 'Portuguese', vision: 'pt-BR', tesseract: 'por', windows: 'pt'),
    OcrLanguage('ru', 'Russian', vision: 'ru-RU', tesseract: 'rus', windows: 'ru'),
    OcrLanguage('zh', 'Chinese (Simplified)', vision: 'zh-Hans', tesseract: 'chi_sim', windows: 'zh-Hans-CN'),
    OcrLanguage('ja', 'Japanese', vision: 'ja-JP', tesseract: 'jpn', windows: 'ja'),
    OcrLanguage('ko', 'Korean', vision: 'ko-KR', tesseract: 'kor', windows: 'ko'),
    OcrLanguage('ar', 'Arabic', vision: 'ar-SA', tesseract: 'ara', windows: 'ar'),
    OcrLanguage('hi', 'Hindi', tesseract: 'hin', windows: 'hi'),
    OcrLanguage('bn', 'Bengali', tesseract: 'ben', windows: 'bn'),
  ];

  static OcrLanguage byId(String id) =>
      all.firstWhere((l) => l.id == id, orElse: () => auto);
}
