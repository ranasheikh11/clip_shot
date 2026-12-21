#include "ocr_channel.h"

#include <windows.h>
#include <flutter/standard_method_codec.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Globalization.h>
#include <winrt/Windows.Graphics.Imaging.h>
#include <winrt/Windows.Media.Ocr.h>
#include <winrt/Windows.Storage.Streams.h>

#include <algorithm>
#include <memory>
#include <sstream>
#include <string>
#include <vector>

using namespace winrt;
using namespace winrt::Windows::Globalization;
using namespace winrt::Windows::Graphics::Imaging;
using namespace winrt::Windows::Media::Ocr;
using namespace winrt::Windows::Storage::Streams;

namespace {

// Decodes PNG bytes -> SoftwareBitmap, runs OCR, returns joined text.
// Runs synchronously (.get()) for simplicity; channel call already
// happens off the platform thread's hot path since it's a single image.
std::string RunOcrOnPngBytes(const std::vector<uint8_t>& png_bytes,
                             const std::string& language_tag) {
  InMemoryRandomAccessStream stream;
  DataWriter writer(stream);
  writer.WriteBytes(array_view<const uint8_t>(png_bytes.data(),
                                               png_bytes.data() + png_bytes.size()));
  writer.StoreAsync().get();
  writer.DetachStream();
  stream.Seek(0);

  BitmapDecoder decoder = BitmapDecoder::CreateAsync(stream).get();

  // The engine rejects images larger than MaxImageDimension() on either side
  // (big retina screenshots), so scale those down instead of failing.
  const uint32_t width = decoder.PixelWidth();
  const uint32_t height = decoder.PixelHeight();
  const uint32_t max_dim = OcrEngine::MaxImageDimension();
  BitmapTransform transform;
  if (width > max_dim || height > max_dim) {
    const double scale = static_cast<double>(max_dim) / (std::max)(width, height);
    transform.ScaledWidth(static_cast<uint32_t>(width * scale));
    transform.ScaledHeight(static_cast<uint32_t>(height * scale));
  }
  SoftwareBitmap bitmap = decoder
      .GetSoftwareBitmapAsync(BitmapPixelFormat::Bgra8, BitmapAlphaMode::Premultiplied,
                              transform, ExifOrientationMode::IgnoreExifOrientation,
                              ColorManagementMode::DoNotColorManage)
      .get();

  // Prefer the language the user picked (a BCP-47 tag such as "en-US");
  // otherwise use the Windows profile languages; finally fall back to English.
  OcrEngine engine = nullptr;
  if (!language_tag.empty()) {
    try {
      Language requested(winrt::to_hstring(language_tag));
      if (OcrEngine::IsLanguageSupported(requested)) {
        engine = OcrEngine::TryCreateFromLanguage(requested);
      }
    } catch (...) {
      // Invalid tag → ignore and fall through.
    }
  }
  if (engine == nullptr) {
    engine = OcrEngine::TryCreateFromUserProfileLanguages();
  }
  if (engine == nullptr) {
    engine = OcrEngine::TryCreateFromLanguage(Language(L"en"));
  }
  if (engine == nullptr) {
    return "";
  }

  OcrResult result = engine.RecognizeAsync(bitmap).get();

  std::wstringstream ws;
  bool first = true;
  for (const auto& line : result.Lines()) {
    if (!first) ws << L"\n";
    ws << line.Text().c_str();
    first = false;
  }

  std::wstring wide = ws.str();
  // Simple UTF-16 -> UTF-8 conversion.
  int size_needed = WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), (int)wide.size(),
                                         nullptr, 0, nullptr, nullptr);
  std::string utf8(size_needed, 0);
  WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), (int)wide.size(), &utf8[0], size_needed,
                       nullptr, nullptr);
  return utf8;
}

}  // namespace

void RegisterOcrChannel(flutter::BinaryMessenger* messenger) {
  auto channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "com.snapocr/ocr",
      &flutter::StandardMethodCodec::GetInstance());

  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() != "recognizeText") {
          result->NotImplemented();
          return;
        }

        const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
        if (!args) {
          result->Error("BAD_ARGS", "imageBytes missing");
          return;
        }
        auto it = args->find(flutter::EncodableValue("imageBytes"));
        if (it == args->end()) {
          result->Error("BAD_ARGS", "imageBytes missing");
          return;
        }
        const auto* bytes = std::get_if<std::vector<uint8_t>>(&it->second);
        if (!bytes) {
          result->Error("BAD_ARGS", "imageBytes wrong type");
          return;
        }

        // Optional: BCP-47 language tag chosen in Settings ("" = automatic).
        std::string language_tag;
        auto lang_it = args->find(flutter::EncodableValue("language"));
        if (lang_it != args->end()) {
          if (const auto* tag = std::get_if<std::string>(&lang_it->second)) {
            language_tag = *tag;
          }
        }

        try {
          std::string text = RunOcrOnPngBytes(*bytes, language_tag);
          result->Success(flutter::EncodableValue(text));
        } catch (const winrt::hresult_error& e) {
          result->Error("OCR_FAILED", winrt::to_string(e.message()));
        }
      });

  // Keep channel alive for the lifetime of the registrar.
  static auto retained_channel = std::move(channel);
}
