/// Things worth acting on inside recognised text: links, emails, phone numbers.
enum InsightKind { link, email, phone }

class Insight {
  const Insight(this.kind, this.value);
  final InsightKind kind;
  final String value;

  /// Only http(s) / mailto / tel are ever opened — never arbitrary schemes.
  Uri? get uri {
    switch (kind) {
      case InsightKind.link:
        final withScheme = value.startsWith(RegExp(r'https?://', caseSensitive: false))
            ? value
            : 'https://$value';
        final u = Uri.tryParse(withScheme);
        if (u == null || !(u.scheme == 'http' || u.scheme == 'https')) return null;
        return u;
      case InsightKind.email:
        return Uri(scheme: 'mailto', path: value);
      case InsightKind.phone:
        return Uri(scheme: 'tel', path: value.replaceAll(RegExp(r'[^\d+]'), ''));
    }
  }
}

abstract final class TextInsights {
  static final _link = RegExp(
    r'''(?:https?://|www\.)[^\s<>"')\]]+[^\s<>"')\].,;:!?]''',
    caseSensitive: false,
  );
  static final _email = RegExp(r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}');
  static final _phone = RegExp(r'(?<![\w@])\+?\d[\d\s().\-]{7,16}\d(?![\w@])');

  /// Finds unique links / emails / phones, in order of appearance, max [limit].
  static List<Insight> find(String text, {int limit = 8}) {
    if (text.trim().isEmpty) return const [];
    final out = <Insight>[];
    final seen = <String>{};

    void collect(RegExp re, InsightKind kind, {bool Function(String)? accept}) {
      for (final m in re.allMatches(text)) {
        final v = m.group(0)!.trim();
        if (accept != null && !accept(v)) continue;
        if (seen.add('${kind.name}:${v.toLowerCase()}')) {
          out.add(Insight(kind, v));
          if (out.length >= limit) return;
        }
      }
    }

    collect(_email, InsightKind.email);
    collect(_link, InsightKind.link, accept: (v) => !v.contains('@'));
    collect(
      _phone,
      InsightKind.phone,
      accept: (v) => v.replaceAll(RegExp(r'\D'), '').length >= 8,
    );
    return out.take(limit).toList();
  }

  // ── Tidy-up helpers ──────────────────────────────────────────────────────

  /// Joins hard-wrapped lines into paragraphs (blank lines are kept).
  static String joinLines(String text) {
    final paragraphs = text.split(RegExp(r'\n\s*\n'));
    return paragraphs
        .map((p) => p
            .split('\n')
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .join(' '))
        .where((p) => p.isNotEmpty)
        .join('\n\n');
  }

  static String removeBlankLines(String text) =>
      text.split('\n').where((l) => l.trim().isNotEmpty).join('\n');

  static String trimSpaces(String text) => text
      .split('\n')
      .map((l) => l.trim().replaceAll(RegExp(r'[ \t]{2,}'), ' '))
      .join('\n');

  static int wordCount(String text) {
    final t = text.trim();
    return t.isEmpty ? 0 : t.split(RegExp(r'\s+')).length;
  }
}
