import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zekat_app_mobile/core/utils/number_parser.dart';

TextEditingValue _applyFormatter(
  ThousandsSeparatorInputFormatter formatter,
  String oldText,
  String newText, {
  int? newOffset,
}) {
  return formatter.formatEditUpdate(
    TextEditingValue(
      text: oldText,
      selection: TextSelection.collapsed(offset: oldText.length),
    ),
    TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newOffset ?? newText.length),
    ),
  );
}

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

    test('disambiguates locale-grouped integers when isTurkish is specified', () {
      expect(parseLocalizedNumber('1,250', isTurkish: false), equals(1250.0));
      expect(parseLocalizedNumber('1,250.75', isTurkish: false), equals(1250.75));
      expect(parseLocalizedNumber('1.250', isTurkish: true), equals(1250.0));
      expect(parseLocalizedNumber('1.250,75', isTurkish: true), equals(1250.75));
    });

    test('round-trips formatForInput through parseLocalizedNumber', () {
      expect(formatForInput(10.125), equals('10,125'));
      expect(formatForInput(1250.0), equals('1250'));
      expect(parseLocalizedNumber(formatForInput(10.125)), equals(10.125));
      expect(parseLocalizedNumber(formatForInput(1250.0)), equals(1250.0));
      expect(
        formatForInput(1234567.5, isTurkish: true, groupThousands: true),
        equals('1.234.567,5'),
      );
      expect(
        formatForInput(1234567.5, isTurkish: false, groupThousands: true),
        equals('1,234,567.5'),
      );
    });
  });

  group('ThousandsSeparatorInputFormatter', () {
    test('formats TR integer and decimal inputs without touching fractional digits', () {
      const formatter = ThousandsSeparatorInputFormatter(isTurkish: true);
      expect(_applyFormatter(formatter, '', '1234').text, '1.234');
      expect(_applyFormatter(formatter, '', '1234567').text, '1.234.567');
      expect(_applyFormatter(formatter, '', '1234,567').text, '1.234,567');
      expect(_applyFormatter(formatter, '', '1234,').text, '1.234,');
      expect(_applyFormatter(formatter, '', '0,125').text, '0,125');
    });

    test('formats EN integer and decimal inputs without touching fractional digits', () {
      const formatter = ThousandsSeparatorInputFormatter(isTurkish: false);
      expect(_applyFormatter(formatter, '', '1234').text, '1,234');
      expect(_applyFormatter(formatter, '', '1234567').text, '1,234,567');
      expect(_applyFormatter(formatter, '', '1234.567').text, '1,234.567');
      expect(_applyFormatter(formatter, '', '1234.').text, '1,234.');
      expect(_applyFormatter(formatter, '', '0.125').text, '0.125');
    });

    test('ignores decimal separator when allowDecimal is false', () {
      const formatter = ThousandsSeparatorInputFormatter(
        isTurkish: true,
        allowDecimal: false,
      );
      expect(_applyFormatter(formatter, '', '1234,56').text, '123.456');
    });

    test('preserves cursor position when inserting digits in the middle', () {
      const formatter = ThousandsSeparatorInputFormatter(isTurkish: true);
      // Old: '1.234', user inserts '9' between '2' and '3' -> '1.2934' (cursor after '9' at index 4)
      final result = _applyFormatter(
        formatter,
        '1.234',
        '1.2934',
        newOffset: 4,
      );
      expect(result.text, '12.934');
      expect(result.selection.baseOffset, 4);
    });

    test('round-trips formatted values through parseLocalizedNumber for TR and EN', () {
      const trFormatter = ThousandsSeparatorInputFormatter(isTurkish: true);
      const enFormatter = ThousandsSeparatorInputFormatter(isTurkish: false);

      for (final value in [1000.0, 1234.5, 9876543.25, 1000000.0]) {
        final trRaw = formatForInput(value, isTurkish: true);
        final trFormatted = _applyFormatter(trFormatter, '', trRaw).text;
        expect(parseLocalizedNumber(trFormatted, isTurkish: true), equals(value));

        final enRaw = formatForInput(value, isTurkish: false);
        final enFormatted = _applyFormatter(enFormatter, '', enRaw).text;
        expect(parseLocalizedNumber(enFormatted, isTurkish: false), equals(value));
      }
    });
  });
}
