import 'package:flutter_test/flutter_test.dart';
import 'package:snap_ocr/utils/formatters.dart';
import 'package:snap_ocr/utils/text_insights.dart';

void main() {
  group('TextInsights.find', () {
    test('finds links, emails and phone numbers once each', () {
      const text = '''
Invoice from Acme. Pay at https://acme.example/pay?id=42.
Questions? help@acme.example or call +1 (415) 555-0134.
Again: help@acme.example and www.acme.example/pay
''';
      final found = TextInsights.find(text);
      expect(found.where((i) => i.kind == InsightKind.email).map((i) => i.value),
          ['help@acme.example']);
      expect(found.where((i) => i.kind == InsightKind.link).length, 2);
      expect(found.any((i) => i.kind == InsightKind.phone), isTrue);
    });

    test('trailing punctuation is not part of a link', () {
      final links = TextInsights.find('See https://example.com/a.').where((i) => i.kind == InsightKind.link);
      expect(links.single.value, 'https://example.com/a');
    });

    test('plain numbers (prices, years) are not phone numbers', () {
      expect(TextInsights.find('Total 1,299.00 USD in 2026'), isEmpty);
    });

    test('only http(s) links ever become openable URIs', () {
      expect(const Insight(InsightKind.link, 'www.example.com').uri?.scheme, 'https');
      expect(const Insight(InsightKind.link, 'javascript:alert(1)').uri, isNull); // never opened
      expect(const Insight(InsightKind.email, 'a@b.co').uri?.scheme, 'mailto');
    });
  });

  group('tidy helpers', () {
    test('joinLines merges wrapped lines but keeps paragraphs', () {
      expect(TextInsights.joinLines('one\ntwo\n\nthree\nfour'), 'one two\n\nthree four');
    });
    test('removeBlankLines', () {
      expect(TextInsights.removeBlankLines('a\n\n  \nb'), 'a\nb');
    });
    test('trimSpaces', () {
      expect(TextInsights.trimSpaces('  a   b  \n c'), 'a b\nc');
    });
    test('wordCount', () {
      expect(TextInsights.wordCount('  hello   big\nworld '), 3);
      expect(TextInsights.wordCount('   '), 0);
    });
  });

  group('Formatters', () {
    final now = DateTime(2026, 12, 21, 15, 0);
    test('friendlyTime', () {
      expect(Formatters.friendlyTime(now.subtract(const Duration(seconds: 5)), now), 'Just now');
      expect(Formatters.friendlyTime(now.subtract(const Duration(minutes: 12)), now), '12 min ago');
      expect(Formatters.friendlyTime(DateTime(2026, 12, 20, 9, 5), now), startsWith('Yesterday'));
    });
    test('groupLabel', () {
      expect(Formatters.groupLabel(DateTime(2026, 12, 21, 1), now), 'Today');
      expect(Formatters.groupLabel(DateTime(2026, 12, 20, 23), now), 'Yesterday');
      expect(Formatters.groupLabel(DateTime(2026, 12, 17), now), 'This week');
      expect(Formatters.groupLabel(DateTime(2026, 10, 3), now), 'October 2026');
    });
    test('plural', () {
      expect(Formatters.plural(1, 'word'), '1 word');
      expect(Formatters.plural(2, 'word'), '2 words');
    });
  });
}
