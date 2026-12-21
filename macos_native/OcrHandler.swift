import Cocoa
import FlutterMacOS
import Vision

// Registers a MethodChannel "com.snapocr/ocr" that runs on-device text
// recognition using Apple's Vision framework (VNRecognizeTextRequest).
// No network calls, works offline.
//
// Arguments from Dart:
//   imageBytes : Uint8List  — PNG/JPEG data
//   language   : String     — Vision language tag (e.g. "en-US"), "" = automatic
//   auto       : Bool       — true when the user chose "Detect automatically"
// Returns: { "text": String, "confidence": Double? }

class OcrHandler: NSObject {

    static func register(with controller: FlutterViewController) {
        let channel = FlutterMethodChannel(
            name: "com.snapocr/ocr",
            binaryMessenger: controller.engine.binaryMessenger
        )
        channel.setMethodCallHandler { call, result in
            switch call.method {
            case "recognizeText":
                guard let args = call.arguments as? [String: Any],
                      let bytes = args["imageBytes"] as? FlutterStandardTypedData else {
                    result(FlutterError(code: "BAD_ARGS", message: "imageBytes missing", details: nil))
                    return
                }
                let language = (args["language"] as? String) ?? ""
                recognizeText(data: bytes.data, language: language) { text, confidence, error in
                    // Always answer on the main thread.
                    DispatchQueue.main.async {
                        if let error = error {
                            result(FlutterError(code: "OCR_FAILED", message: error.localizedDescription, details: nil))
                        } else {
                            var payload: [String: Any] = ["text": text ?? ""]
                            if let confidence = confidence { payload["confidence"] = confidence }
                            result(payload)
                        }
                    }
                }
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    private static func recognizeText(
        data: Data,
        language: String,
        completion: @escaping (String?, Double?, Error?) -> Void
    ) {
        guard let nsImage = NSImage(data: data),
              let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            completion(nil, nil, NSError(
                domain: "OcrHandler", code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Could not decode image"]
            ))
            return
        }

        DispatchQueue.global(qos: .userInitiated).async {
            func run(languages: [String]) throws -> (String, Double?) {
                var lines: [String] = []
                var confidences: [Double] = []

                let request = VNRecognizeTextRequest { request, _ in
                    guard let observations = request.results as? [VNRecognizedTextObservation] else { return }
                    for obs in observations {
                        if let best = obs.topCandidates(1).first {
                            lines.append(best.string)
                            confidences.append(Double(best.confidence))
                        }
                    }
                }
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                if !languages.isEmpty {
                    request.recognitionLanguages = languages
                } else if #available(macOS 13.0, *) {
                    request.automaticallyDetectsLanguage = true
                }

                try VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
                let average = confidences.isEmpty ? nil : confidences.reduce(0, +) / Double(confidences.count)
                return (lines.joined(separator: "\n"), average)
            }

            do {
                let wanted = language.isEmpty ? [] : [language]
                do {
                    let (text, confidence) = try run(languages: wanted)
                    completion(text, confidence, nil)
                } catch {
                    // A language Vision doesn't offer → fall back to automatic.
                    if wanted.isEmpty { throw error }
                    let (text, confidence) = try run(languages: [])
                    completion(text, confidence, nil)
                }
            } catch {
                completion(nil, nil, error)
            }
        }
    }
}
