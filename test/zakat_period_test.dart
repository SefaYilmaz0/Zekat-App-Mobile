import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:zekat_app_mobile/core/domain/enums.dart';
import 'package:zekat_app_mobile/core/utils/zakat_period.dart';
import 'package:zekat_app_mobile/features/exchange_rates/domain/exchange_rate_model.dart';
import 'package:zekat_app_mobile/features/history/domain/history_model.dart';

HistoryModel _makeHistory({
  required double amount,
  String currency = 'TRY',
  String? periodKey,
}) {
  return HistoryModel(
    id: 1,
    period: 'Zekat Ödemesi',
    gregorian: 'Mayıs 2026',
    amount: amount,
    currency: currency,
    status: 'paid',
    assetCount: 1,
    date: '2026-05-10T10:00:00.000',
    assets: const [],
    liabilities: const [],
    periodKey: periodKey,
  );
}

void main() {
  final sampleRates = [
    ExchangeRateModel(
      currencyCode: 'USD',
      currencyName: 'USD',
      buyingPrice: 40.0,
      sellingPrice: 40.0,
      lastUpdate: DateTime(2026, 5, 10),
    ),
    ExchangeRateModel(
      currencyCode: 'EUR',
      currencyName: 'EUR',
      buyingPrice: 50.0,
      sellingPrice: 50.0,
      lastUpdate: DateTime(2026, 5, 10),
    ),
  ];

  group('computePeriodKeyFromHijri', () {
    test('returns hijri-{year} when hawl is unset or invalid', () {
      expect(
        computePeriodKeyFromHijri(
          currentHijriYear: 1447,
          currentHijriMonth: 9,
          currentHijriDay: 15,
        ),
        'hijri-1447',
      );
      expect(
        computePeriodKeyFromHijri(
          currentHijriYear: 1447,
          currentHijriMonth: 9,
          currentHijriDay: 15,
          hawlMonth: 9,
          hawlDay: null,
        ),
        'hijri-1447',
      );
      expect(
        computePeriodKeyFromHijri(
          currentHijriYear: 1447,
          currentHijriMonth: 9,
          currentHijriDay: 15,
          hawlMonth: 13,
          hawlDay: 1,
        ),
        'hijri-1447',
      );
    });

    test('returns previous hijri year before anniversary and current year on/after', () {
      // Before anniversary: 10 Şaban 1447 with 15 Ramazan hawl -> havl-1446
      expect(
        computePeriodKeyFromHijri(
          currentHijriYear: 1447,
          currentHijriMonth: 8,
          currentHijriDay: 10,
          hawlMonth: 9,
          hawlDay: 15,
        ),
        'havl-1446',
      );

      // Same month, day before anniversary: 14 Ramazan 1447 -> havl-1446
      expect(
        computePeriodKeyFromHijri(
          currentHijriYear: 1447,
          currentHijriMonth: 9,
          currentHijriDay: 14,
          hawlMonth: 9,
          hawlDay: 15,
        ),
        'havl-1446',
      );

      // Exact anniversary day: 15 Ramazan 1447 -> havl-1447
      expect(
        computePeriodKeyFromHijri(
          currentHijriYear: 1447,
          currentHijriMonth: 9,
          currentHijriDay: 15,
          hawlMonth: 9,
          hawlDay: 15,
        ),
        'havl-1447',
      );

      // After anniversary in same Hijri year: 10 Şevval 1447 -> havl-1447
      expect(
        computePeriodKeyFromHijri(
          currentHijriYear: 1447,
          currentHijriMonth: 10,
          currentHijriDay: 10,
          hawlMonth: 9,
          hawlDay: 15,
        ),
        'havl-1447',
      );

      // Start of next Hijri year before anniversary: 1 Muharrem 1448 -> havl-1447
      expect(
        computePeriodKeyFromHijri(
          currentHijriYear: 1448,
          currentHijriMonth: 1,
          currentHijriDay: 1,
          hawlMonth: 9,
          hawlDay: 15,
        ),
        'havl-1447',
      );
    });
  });

  group('computePeriodKey', () {
    test('converts Gregorian DateTime to expected hijri/havl key', () {
      final date = DateTime(2026, 5, 10);
      final hijri = HijriCalendar.fromDate(date);

      expect(
        computePeriodKey(now: date),
        'hijri-${hijri.hYear}',
      );
      expect(
        computePeriodKey(
          now: date,
          hawlMonth: hijri.hMonth,
          hawlDay: hijri.hDay,
        ),
        'havl-${hijri.hYear}',
      );
    });
  });

  group('convertCurrencyAmount', () {
    test('handles same currency, TRY/USD, and cross EUR/USD conversions', () {
      expect(
        convertCurrencyAmount(
          amount: 250,
          fromCurrencyCode: 'TRY',
          toCurrencyCode: 'try',
          exchangeRates: sampleRates,
        ),
        250.0,
      );
      expect(
        convertCurrencyAmount(
          amount: 100,
          fromCurrencyCode: 'USD',
          toCurrencyCode: 'TRY',
          exchangeRates: sampleRates,
        ),
        4000.0,
      );
      expect(
        convertCurrencyAmount(
          amount: 4000,
          fromCurrencyCode: 'TRY',
          toCurrencyCode: 'USD',
          exchangeRates: sampleRates,
        ),
        100.0,
      );
      // 100 EUR (50 TRY) = 5000 TRY = 125 USD (40 TRY)
      expect(
        convertCurrencyAmount(
          amount: 100,
          fromCurrencyCode: 'EUR',
          toCurrencyCode: 'USD',
          exchangeRates: sampleRates,
        ),
        125.0,
      );
    });
  });

  group('calculatePaidForPeriod and summarizePeriodPayment', () {
    test('ignores legacy records with null periodKey and other periods', () {
      final items = [
        _makeHistory(amount: 3000, periodKey: null),
        _makeHistory(amount: 2500, periodKey: 'havl-1446'),
        _makeHistory(amount: 1500, periodKey: 'havl-1447'),
      ];

      final paid = calculatePaidForPeriod(
        historyItems: items,
        periodKey: 'havl-1447',
        targetCurrency: AppCurrency.tryCurrency,
        exchangeRates: sampleRates,
      );
      expect(paid, 1500.0);
    });

    test('aggregates multiple and multi-currency payments for the active period', () {
      final items = [
        _makeHistory(amount: 4000, currency: 'TRY', periodKey: 'havl-1447'),
        // 100 USD * 40 = 4000 TRY
        _makeHistory(amount: 100, currency: 'USD', periodKey: 'havl-1447'),
      ];

      final summary = summarizePeriodPayment(
        periodKey: 'havl-1447',
        calculatedZakat: 10000,
        historyItems: items,
        targetCurrency: AppCurrency.tryCurrency,
        exchangeRates: sampleRates,
      );

      expect(summary.calculated, 10000.0);
      expect(summary.paid, 8000.0);
      expect(summary.remaining, 2000.0);
      expect(summary.status, PeriodPaymentStatus.partiallyPaid);
      expect(summary.canRecordPayment, isTrue);
      expect(summary.isFullyPaid, isFalse);
    });

    test('returns pending when no payments recorded (both >0 and 0 calculated)', () {
      final duePending = summarizePeriodPayment(
        periodKey: 'havl-1447',
        calculatedZakat: 5000,
        historyItems: const [],
        targetCurrency: AppCurrency.tryCurrency,
        exchangeRates: sampleRates,
      );
      expect(duePending.status, PeriodPaymentStatus.pending);
      expect(duePending.remaining, 5000.0);
      expect(duePending.canRecordPayment, isTrue);
      expect(duePending.isFullyPaid, isFalse);

      final zeroPending = summarizePeriodPayment(
        periodKey: 'havl-1447',
        calculatedZakat: 0,
        historyItems: const [],
        targetCurrency: AppCurrency.tryCurrency,
        exchangeRates: sampleRates,
      );
      expect(zeroPending.status, PeriodPaymentStatus.pending);
      expect(zeroPending.remaining, 0.0);
      expect(zeroPending.canRecordPayment, isFalse);
      expect(zeroPending.isFullyPaid, isFalse);
    });

    test('marks period as paid when partial payments sum to calculated amount or within epsilon', () {
      final exact = summarizePeriodPayment(
        periodKey: 'havl-1447',
        calculatedZakat: 10000,
        historyItems: [
          _makeHistory(amount: 4000, periodKey: 'havl-1447'),
          _makeHistory(amount: 6000, periodKey: 'havl-1447'),
        ],
        targetCurrency: AppCurrency.tryCurrency,
        exchangeRates: sampleRates,
      );
      expect(exact.status, PeriodPaymentStatus.paid);
      expect(exact.remaining, 0.0);
      expect(exact.isFullyPaid, isTrue);
      expect(exact.canRecordPayment, isFalse);

      final withinEpsilon = summarizePeriodPayment(
        periodKey: 'havl-1447',
        calculatedZakat: 1000.0,
        historyItems: [
          _makeHistory(amount: 999.995, periodKey: 'havl-1447'),
        ],
        targetCurrency: AppCurrency.tryCurrency,
        exchangeRates: sampleRates,
      );
      expect(withinEpsilon.status, PeriodPaymentStatus.paid);
      expect(withinEpsilon.remaining, 0.0);
      expect(withinEpsilon.isFullyPaid, isTrue);
      expect(withinEpsilon.canRecordPayment, isFalse);
    });
  });

  group('validatePaymentAmount', () {
    test('rejects empty, non-numeric, zero, negative, and exceeding amounts with TR/EN errors', () {
      expect(
        validatePaymentAmount(input: '', maxRemaining: 100, language: Language.tr),
        "0'dan büyük geçerli bir tutar girin.",
      );
      expect(
        validatePaymentAmount(input: 'abc', maxRemaining: 100, language: Language.en),
        'Enter a valid amount greater than 0.',
      );
      expect(
        validatePaymentAmount(input: '0', maxRemaining: 100, language: Language.tr),
        "0'dan büyük geçerli bir tutar girin.",
      );
      expect(
        validatePaymentAmount(input: '-50', maxRemaining: 100, language: Language.en),
        'Enter a valid amount greater than 0.',
      );
      expect(
        validatePaymentAmount(input: '100,01', maxRemaining: 100, language: Language.tr),
        'Tutar kalan zekat tutarını aşamaz.',
      );
      expect(
        validatePaymentAmount(input: '100.01', maxRemaining: 100, language: Language.en),
        'Amount cannot exceed the remaining zakat.',
      );
    });

    test('accepts valid partial, full, and localized numbers', () {
      expect(
        validatePaymentAmount(input: '50,5', maxRemaining: 100, language: Language.tr),
        isNull,
      );
      expect(
        validatePaymentAmount(input: '1.250,50', maxRemaining: 1250.5, language: Language.tr),
        isNull,
      );
      expect(
        validatePaymentAmount(input: '1,250.50', maxRemaining: 1250.5, language: Language.en),
        isNull,
      );
    });
  });
}
