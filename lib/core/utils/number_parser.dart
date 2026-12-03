/// Yerelleştirilmiş (TR/EN) sayısal girişleri ayrıştırır ve düzenleme alanları için biçimlendirir.
double? parseLocalizedNumber(String input) {
  var cleaned = input.replaceAll(RegExp(r'[\s₺$€]'), '');
  if (cleaned.isEmpty) return null;

  final hasComma = cleaned.contains(',');
  final hasDot = cleaned.contains('.');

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
    final dotCount = '.'.allMatches(cleaned).length;
    if (dotCount > 1) {
      cleaned = cleaned.replaceAll('.', '');
    } else {
      final parts = cleaned.split('.');
      final intPart = parts[0];
      final fracPart = parts[1];
      final isThousandsOnly = fracPart.length == 3 &&
          intPart.isNotEmpty &&
          intPart != '0' &&
          RegExp(r'^\d+$').hasMatch(intPart) &&
          RegExp(r'^\d+$').hasMatch(fracPart);
      if (isThousandsOnly) {
        cleaned = '$intPart$fracPart';
      }
    }
  }

  final parsed = double.tryParse(cleaned);
  if (parsed == null || parsed.isNaN || parsed.isInfinite || parsed < 0) {
    return null;
  }
  return parsed;
}

/// Düzenleme formlarındaki TextEditingController ön dolumu için binlik ayırıcısız,
/// ondalık ayracı virgül olan temiz metin üretir.
String formatForInput(double value) {
  if (value.isNaN || value.isInfinite) return '';
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  var formatted = value.toStringAsFixed(6);
  formatted = formatted.replaceFirst(RegExp(r'0+$'), '');
  formatted = formatted.replaceFirst(RegExp(r'\.$'), '');
  return formatted.replaceAll('.', ',');
}
