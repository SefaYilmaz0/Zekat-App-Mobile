import '../domain/enums.dart';
import '../../features/exchange_rates/domain/exchange_rate_model.dart';

enum RateFreshnessStatus { fresh, stale, fallback }

const Duration rateStaleThreshold = Duration(hours: 24);

String formatRateTime(DateTime dateTime) {
  final hh = dateTime.hour.toString().padLeft(2, '0');
  final mm = dateTime.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

String formatRateDateTime(DateTime lastUpdate, DateTime now) {
  final isSameDay =
      lastUpdate.year == now.year &&
      lastUpdate.month == now.month &&
      lastUpdate.day == now.day;
  final time = formatRateTime(lastUpdate);
  if (isSameDay) {
    return time;
  }
  final dd = lastUpdate.day.toString().padLeft(2, '0');
  final mo = lastUpdate.month.toString().padLeft(2, '0');
  return '$dd.$mo.${lastUpdate.year} $time';
}

String? displayRateSource(String source, Language language) {
  final trimmed = source.trim();
  if (trimmed.isEmpty || trimmed == 'unknown') {
    return null;
  }
  if (trimmed == 'offline') {
    return language == Language.tr ? 'Çevrimdışı' : 'Offline';
  }
  return trimmed;
}

RateFreshnessStatus evaluateRateFreshness({
  required DateTime lastUpdate,
  required bool isFallback,
  required DateTime now,
}) {
  if (isFallback) {
    return RateFreshnessStatus.fallback;
  }
  final age = now.difference(lastUpdate);
  if (!age.isNegative && age >= rateStaleThreshold) {
    return RateFreshnessStatus.stale;
  }
  return RateFreshnessStatus.fresh;
}

String rateFreshnessLabel(
  DateTime lastUpdate,
  bool isFallback,
  DateTime now, {
  String source = 'unknown',
  Language language = Language.tr,
}) {
  final isTr = language == Language.tr;
  final status = evaluateRateFreshness(
    lastUpdate: lastUpdate,
    isFallback: isFallback,
    now: now,
  );

  switch (status) {
    case RateFreshnessStatus.fallback:
      return isTr
          ? '⚠ Tahmini kur kullanılıyor'
          : '⚠ Using estimated rates';
    case RateFreshnessStatus.stale:
      final rawDays = now.difference(lastUpdate).inDays;
      final days = rawDays < 1 ? 1 : rawDays;
      if (isTr) {
        return '⚠ Çevrimdışı – son kur $days gün önce';
      }
      return days == 1
          ? '⚠ Offline – last rate 1 day ago'
          : '⚠ Offline – last rate $days days ago';
    case RateFreshnessStatus.fresh:
      final time = formatRateTime(lastUpdate);
      final src = displayRateSource(source, language);
      final prefix = isTr ? 'Kurlar' : 'Rates';
      return src != null ? '$prefix $time · $src' : '$prefix $time';
  }
}

String formatSettingsLastUpdate(
  DateTime lastUpdate,
  bool isFallback,
  DateTime now, {
  String source = 'unknown',
  Language language = Language.tr,
}) {
  final isTr = language == Language.tr;
  if (isFallback) {
    return isTr
        ? 'Son Güncelleme: Tahmini kur (Çevrimdışı)'
        : 'Last Sync: Estimated rates (Offline)';
  }
  final dt = formatRateDateTime(lastUpdate, now);
  final src = displayRateSource(source, language);
  final detail = src != null ? '$dt · $src' : dt;
  return isTr ? 'Son Güncelleme: $detail' : 'Last Sync: $detail';
}

ExchangeRateModel? primaryRateFrom(List<ExchangeRateModel> rates) {
  if (rates.isEmpty) {
    return null;
  }
  for (final rate in rates) {
    if (rate.currencyCode == 'GOLD') {
      return rate;
    }
  }
  return rates.first;
}
