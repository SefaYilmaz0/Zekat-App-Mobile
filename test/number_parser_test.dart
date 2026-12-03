import 'package:flutter_test/flutter_test.dart';
import 'package:zekat_app_mobile/core/utils/number_parser.dart';

void main() {
  group('parseLocalizedNumber', () {
    test('parses standard, Turkish, English and currency-prefixed inputs', () {
      expect(parseLocalizedNumber('1250'), equals(1250.0));
      expect(parseLocalizedNumber('1250,5'), equals(1250.5));
      expect(parseLocalizedNumber('1.250,50'), equals(1250.5));
      expect(parseLocalizedNumber('1,250.50'), equals(1250.5));
      expect(parseLocalizedNumber('1.250'), equals(1250.0));
      expect(parseLocalizedNumber('0.125'), equals(0.125));
      expect(parseLocalizedNumber('12.5'), equals(12.5));
      expect(parseLocalizedNumber('1.234.567'), equals(1234567.0));
      expect(parseLocalizedNumber(' ₺ 1.000 '), equals(1000.0));
      expect(parseLocalizedNumber('abc'), isNull);
      expect(parseLocalizedNumber(''), isNull);
      expect(parseLocalizedNumber('-5'), isNull);
    });

    test('round-trips formatForInput through parseLocalizedNumber', () {
      expect(formatForInput(10.125), equals('10,125'));
      expect(formatForInput(1250.0), equals('1250'));
      expect(parseLocalizedNumber(formatForInput(10.125)), equals(10.125));
      expect(parseLocalizedNumber(formatForInput(1250.0)), equals(1250.0));
    });
  });
}
