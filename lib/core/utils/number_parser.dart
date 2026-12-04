import 'package:flutter/services.dart';

/// Yerelleştirilmiş (TR/EN) sayısal girişleri ayrıştırır ve düzenleme alanları için biçimlendirir.
double? parseLocalizedNumber(String input, {bool? isTurkish}) {
  var cleaned = input.replaceAll(RegExp(r'[\s₺$€]'), '');
  if (cleaned.isEmpty) return null;

  final hasComma = cleaned.contains(',');
  final hasDot = cleaned.contains('.');

  if (isTurkish == false) {
    // EN biçimi: ',' daima binlik ayırıcıdır, '.' ondalık ayırıcıdır.
    cleaned = cleaned.replaceAll(',', '');
    if ('.'.allMatches(cleaned).length > 1) {
      cleaned = cleaned.replaceAll('.', '');
    }
  } else if (isTurkish == true) {
    // TR biçimi: ',' ondalık ayırıcıdır, '.' binlik ayırıcıdır (tek '.' için sezgisel kontrol korunur).
    if (hasComma) {
      cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
    } else if (hasDot) {
      cleaned = _normalizeDotOnly(cleaned);
    }
  } else {
    if (hasComma && hasDot) {
      final lastComma = cleaned.lastIndexOf(',');
      final lastDot = cleaned.lastIndexOf('.');
      if (lastComma > lastDot) {
        cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
      } else {
        cleaned = cleaned.replaceAll(',', '');
      }
    } else if (hasComma) {
      final commaCount = ','.allMatches(cleaned).length;
      if (commaCount == 1) {
        cleaned = cleaned.replaceAll(',', '.');
      } else {
        cleaned = cleaned.replaceAll(',', '');
      }
    } else if (hasDot) {
      cleaned = _normalizeDotOnly(cleaned);
    }
  }

  final parsed = double.tryParse(cleaned);
  if (parsed == null || parsed.isNaN || parsed.isInfinite || parsed < 0) {
    return null;
  }
  return parsed;
}

String _normalizeDotOnly(String cleaned) {
  final dotCount = '.'.allMatches(cleaned).length;
  if (dotCount > 1) {
    return cleaned.replaceAll('.', '');
  }
  final parts = cleaned.split('.');
  final intPart = parts[0];
  final fracPart = parts[1];
  final isThousandsOnly = fracPart.length == 3 &&
      intPart.isNotEmpty &&
      intPart != '0' &&
      RegExp(r'^\d+$').hasMatch(intPart) &&
      RegExp(r'^\d+$').hasMatch(fracPart);
  if (isThousandsOnly) {
    return '$intPart$fracPart';
  }
  return cleaned;
}

/// Tam sayı rakam dizisini sağdan sola üçerli gruplar (`1234567` -> `1.234.567`).
String formatGroupedInteger(String digits, String separator) {
  if (digits.isEmpty) return '';
  final buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    if (i > 0 && remaining % 3 == 0) {
      buffer.write(separator);
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Düzenleme formlarındaki TextEditingController ön dolumu için temiz metin üretir.
String formatForInput(
  double value, {
  bool isTurkish = true,
  bool groupThousands = false,
}) {
  if (value.isNaN || value.isInfinite) return '';
  final decimalSep = isTurkish ? ',' : '.';
  final thousandsSep = isTurkish ? '.' : ',';

  String raw;
  if (value == value.roundToDouble()) {
    raw = value.toInt().toString();
  } else {
    raw = value.toStringAsFixed(6);
    raw = raw.replaceFirst(RegExp(r'0+$'), '');
    raw = raw.replaceFirst(RegExp(r'\.$'), '');
  }

  if (!groupThousands) {
    return raw.replaceAll('.', decimalSep);
  }

  final parts = raw.split('.');
  final groupedInt = formatGroupedInteger(parts[0], thousandsSep);
  if (parts.length > 1) {
    return '$groupedInt$decimalSep${parts[1]}';
  }
  return groupedInt;
}

/// Tam sayı kısmını yerel binlik ayırıcıyla (TR `.` / EN `,`) gruplayan,
/// ondalık kısma dokunmayan giriş biçimlendirici.
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  final bool isTurkish;
  final bool allowDecimal;

  const ThousandsSeparatorInputFormatter({
    required this.isTurkish,
    this.allowDecimal = true,
  });

  String get thousandsSeparator => isTurkish ? '.' : ',';
  String get decimalSeparator => isTurkish ? ',' : '.';

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) {
      return newValue;
    }

    final decSep = decimalSeparator;
    final firstDecIdx = allowDecimal ? text.indexOf(decSep) : -1;
    final hasDecimal = firstDecIdx >= 0;

    final cursorPos = newValue.selection.baseOffset.clamp(0, text.length);
    var meaningfulBeforeCursor = 0;
    for (int i = 0; i < cursorPos; i++) {
      final ch = text[i];
      if (_isAsciiDigit(ch) || (hasDecimal && i == firstDecIdx)) {
        meaningfulBeforeCursor++;
      }
    }

    final rawInt = hasDecimal ? text.substring(0, firstDecIdx) : text;
    final intDigits = rawInt.replaceAll(RegExp(r'[^0-9]'), '');
    final groupedInt = formatGroupedInteger(intDigits, thousandsSeparator);

    String formatted;
    if (hasDecimal) {
      final rawFrac = text.substring(firstDecIdx + 1);
      final fracDigits = rawFrac.replaceAll(RegExp(r'[^0-9]'), '');
      formatted = '$groupedInt$decSep$fracDigits';
    } else {
      formatted = groupedInt;
    }

    var newCursor = 0;
    var seenMeaningful = 0;
    while (newCursor < formatted.length &&
        seenMeaningful < meaningfulBeforeCursor) {
      final ch = formatted[newCursor];
      if (_isAsciiDigit(ch) || ch == decSep) {
        seenMeaningful++;
      }
      newCursor++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: newCursor),
    );
  }

  static bool _isAsciiDigit(String ch) {
    final code = ch.codeUnitAt(0);
    return code >= 48 && code <= 57;
  }
}
