import 'dart:typed_data';

/// One saved capture: the picture, the text we read from it, and when.
class CaptureItem {
  CaptureItem({
    required this.id,
    required this.imagePath,
    required this.extractedText,
    required this.createdAt,
    this.favorite = false,
    this.imageBytes,
  });

  final String id;

  /// File on disk (desktop). Empty on the web, where [imageBytes] is used.
  final String imagePath;
  final String extractedText;
  final DateTime createdAt;
  final bool favorite;

  /// In-memory picture, only populated on the web (not stored in the DB).
  final Uint8List? imageBytes;

  bool get hasText => extractedText.trim().isNotEmpty;

  int get wordCount {
    final t = extractedText.trim();
    if (t.isEmpty) return 0;
    return t.split(RegExp(r'\s+')).length;
  }

  CaptureItem copyWith({
    String? imagePath,
    String? extractedText,
    bool? favorite,
    Uint8List? imageBytes,
  }) {
    return CaptureItem(
      id: id,
      imagePath: imagePath ?? this.imagePath,
      extractedText: extractedText ?? this.extractedText,
      createdAt: createdAt,
      favorite: favorite ?? this.favorite,
      imageBytes: imageBytes ?? this.imageBytes,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'imagePath': imagePath,
      'extractedText': extractedText,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'favorite': favorite ? 1 : 0,
    };
  }

  factory CaptureItem.fromMap(Map<String, dynamic> map) {
    return CaptureItem(
      id: map['id'] as String,
      imagePath: (map['imagePath'] as String?) ?? '',
      extractedText: (map['extractedText'] as String?) ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      favorite: ((map['favorite'] as num?) ?? 0) != 0,
    );
  }
}
