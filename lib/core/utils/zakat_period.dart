import 'dart:math' as math;
import 'package:hijri/hijri_calendar.dart';

import '../constants/currency_constants.dart';
import '../domain/enums.dart';
import '../../features/exchange_rates/domain/exchange_rate_model.dart';
import '../../features/history/domain/history_model.dart';
import 'number_parser.dart';

const double zakatPaymentEpsilon = 0.01;

enum PeriodPaymentStatus { pending, partiallyPaid, paid }

class PeriodPaymentSummary {
  final String periodKey;
  final double calculated;
  final double paid;
  final double remaining;
  final PeriodPaymentStatus status;

  const PeriodPaymentSummary({
    required this.periodKey,
    required this.calculated,
    required this.paid,
    required this.remaining,
    required this.status,
  });

  bool get isFullyPaid => status == PeriodPaymentStatus.paid;

  bool get canRecordPayment => remaining > zakatPaymentEpsilon;
}

String appCurrencyCode(AppCurrency currency) {
  switch (currency) {
    case AppCurrency.tryCurrency:
      return 'TRY';
    case AppCurrency.usd:
      return 'USD';
    case AppCurrency.eur:
      return 'EUR';
  }
}

String computePeriodKeyFromHijri({
  required int currentHijriYear,
  required int currentHijriMonth,
  required int currentHijriDay,
  int? hawlMonth,
  int? hawlDay,
}) {
  if (hawlMonth == null ||
      hawlDay == null ||
      hawlMonth < 1 ||
      hawlMonth > 12 ||
      hawlDay < 1 ||
      hawlDay > 30) {
    return 'hijri-$currentHijriYear';
  }

  final hasReachedAnniversary =
      currentHijriMonth > hawlMonth ||
      (currentHijriMonth == hawlMonth && currentHijriDay >= hawlDay);
  final periodYear = hasReachedAnniversary
      ? currentHijriYear
      : currentHijriYear - 1;
  return 'havl-$periodYear';
}

String computePeriodKey({
  required DateTime now,
  int? hawlMonth,
  int? hawlDay,
}) {
  final hijri = HijriCalendar.fromDate(now);
  return computePeriodKeyFromHijri(
    currentHijriYear: hijri.hYear,
    currentHijriMonth: hijri.hMonth,
    currentHijriDay: hijri.hDay,
    hawlMonth: hawlMonth,
    hawlDay: hawlDay,
  );
}

double convertCurrencyAmount({
  required double amount,
  required String fromCurrencyCode,
  required String toCurrencyCode,
  required List<ExchangeRateModel> exchangeRates,
}) {
  final from = fromCurrencyCode.toUpperCase();
  final to = toCurrencyCode.toUpperCase();
  if (from == to) {
    return amount;
  }
  final fromToTry = CurrencyConstants.getCurrencyToTryRate(from, exchangeRates);
  final toToTry = CurrencyConstants.getCurrencyToTryRate(to, exchangeRates);
  return (amount * fromToTry) / (toToTry > 0 ? toToTry : 1.0);
}

double calculatePaidForPeriod({
  required Iterable<HistoryModel> historyItems,
  required String periodKey,
  required AppCurrency targetCurrency,
  required List<ExchangeRateModel> exchangeRates,
}) {
  final targetCode = appCurrencyCode(targetCurrency);
  var totalPaid = 0.0;
  for (final item in historyItems) {
    if (item.periodKey == null || item.periodKey != periodKey) {
      continue;
    }
    if (item.amount <= 0) {
      continue;
    }
    totalPaid += convertCurrencyAmount(
      amount: item.amount,
      fromCurrencyCode: item.currency,
      toCurrencyCode: targetCode,
      exchangeRates: exchangeRates,
    );
  }
  return totalPaid;
}

PeriodPaymentSummary summarizePeriodPayment({
  required String periodKey,
  required double calculatedZakat,
  required Iterable<HistoryModel> historyItems,
  required AppCurrency targetCurrency,
  required List<ExchangeRateModel> exchangeRates,
}) {
  final safeCalculated = math.max(0.0, calculatedZakat);
  final paid = calculatePaidForPeriod(
    historyItems: historyItems,
    periodKey: periodKey,
    targetCurrency: targetCurrency,
    exchangeRates: exchangeRates,
  );
  final rawRemaining = math.max(0.0, safeCalculated - paid);

  final PeriodPaymentStatus status;
  if (paid <= zakatPaymentEpsilon) {
    status = PeriodPaymentStatus.pending;
  } else if (rawRemaining <= zakatPaymentEpsilon) {
    status = PeriodPaymentStatus.paid;
  } else {
    status = PeriodPaymentStatus.partiallyPaid;
  }

  final remaining = rawRemaining <= zakatPaymentEpsilon ? 0.0 : rawRemaining;

  return PeriodPaymentSummary(
    periodKey: periodKey,
    calculated: safeCalculated,
    paid: paid,
    remaining: remaining,
    status: status,
  );
}

String? validatePaymentAmount({
  required String input,
  required double maxRemaining,
  required Language language,
}) {
  final isTr = language == Language.tr;
  final parsed = parseLocalizedNumber(input, isTurkish: isTr);
  if (parsed == null || parsed <= 0) {
    return isTr
        ? "0'dan büyük geçerli bir tutar girin."
        : 'Enter a valid amount greater than 0.';
  }
  if (parsed > maxRemaining + 1e-6) {
    return isTr
        ? 'Tutar kalan zekat tutarını aşamaz.'
        : 'Amount cannot exceed the remaining zakat.';
  }
  return null;
}
