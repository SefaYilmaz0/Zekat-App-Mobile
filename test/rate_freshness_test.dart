import 'package:flutter_test/flutter_test.dart';
import 'package:zekat_app_mobile/core/domain/enums.dart';
import 'package:zekat_app_mobile/core/utils/rate_freshness.dart';
import 'package:zekat_app_mobile/features/exchange_rates/domain/exchange_rate_model.dart';

void main() {
  group('evaluateRateFreshness', () {
    final now = DateTime(2026, 5, 10, 14, 30);

    test('returns fresh for recent rates (5 minutes ago)', () {
      final status = evaluateRateFreshness(
        lastUpdate: now.subtract(const Duration(minutes: 5)),
        isFallback: false,
        now: now,
      );
      expect(status, RateFreshnessStatus.fresh);
    });

    test('returns fresh at 23h 59m boundary', () {
      final status = evaluateRateFreshness(
        lastUpdate: now.subtract(const Duration(hours: 23, minutes: 59)),
        isFallback: false,
        now: now,
      );
      expect(status, RateFreshnessStatus.fresh);
    });

    test('returns stale at exactly 24h boundary', () {
      final status = evaluateRateFreshness(
        lastUpdate: now.subtract(const Duration(hours: 24)),
        isFallback: false,
        now: now,
      );
      expect(status, RateFreshnessStatus.stale);
    });

    test('returns stale for 3 days old rate', () {
      final status = evaluateRateFreshness(
        lastUpdate: now.subtract(const Duration(days: 3)),
        isFallback: false,
        now: now,
      );
      expect(status, RateFreshnessStatus.stale);
    });

    test('returns fallback when isFallback is true even if lastUpdate is now', () {
      final status = evaluateRateFreshness(
        lastUpdate: now,
        isFallback: true,
        now: now,
      );
      expect(status, RateFreshnessStatus.fallback);
    });

    test('returns fresh when lastUpdate is slightly in the future (clock skew)', () {
      final status = evaluateRateFreshness(
        lastUpdate: now.add(const Duration(minutes: 3)),
        isFallback: false,
        now: now,
      );
      expect(status, RateFreshnessStatus.fresh);
    });
  });

  group('rateFreshnessLabel', () {
    test('formats fresh TR rate with Truncgil source', () {
      final now = DateTime(2026, 5, 10, 14, 15);
      final lastUpdate = DateTime(2026, 5, 10, 14, 5);
      expect(
        rateFreshnessLabel(
          lastUpdate,
          false,
          now,
          source: 'Truncgil',
          language: Language.tr,
        ),
        'Kurlar 14:05 · Truncgil',
      );
    });

    test('formats fresh EN rate with GenelPara source', () {
      final now = DateTime(2026, 5, 10, 10, 0);
      final lastUpdate = DateTime(2026, 5, 10, 9, 30);
      expect(
        rateFreshnessLabel(
          lastUpdate,
          false,
          now,
          source: 'GenelPara',
          language: Language.en,
        ),
        'Rates 09:30 · GenelPara',
      );
    });

    test('omits source when source is unknown', () {
      final now = DateTime(2026, 5, 10, 14, 15);
      final lastUpdate = DateTime(2026, 5, 10, 14, 5);
      expect(
        rateFreshnessLabel(
          lastUpdate,
          false,
          now,
          source: 'unknown',
          language: Language.tr,
        ),
        'Kurlar 14:05',
      );
      expect(
        rateFreshnessLabel(
          lastUpdate,
          false,
          now,
          source: 'unknown',
          language: Language.en,
        ),
        'Rates 14:05',
      );
    });

    test('formats stale TR labels for 25 hours and 72 hours', () {
      final now = DateTime(2026, 5, 10, 14, 0);
      expect(
        rateFreshnessLabel(
          now.subtract(const Duration(hours: 25)),
          false,
          now,
          source: 'Truncgil',
          language: Language.tr,
        ),
        '⚠ Çevrimdışı – son kur 1 gün önce',
      );
      expect(
        rateFreshnessLabel(
          now.subtract(const Duration(hours: 72)),
          false,
          now,
          source: 'Truncgil',
          language: Language.tr,
        ),
        '⚠ Çevrimdışı – son kur 3 gün önce',
      );
    });

    test('formats stale EN labels for 25 hours (singular) and 72 hours (plural)', () {
      final now = DateTime(2026, 5, 10, 14, 0);
      expect(
        rateFreshnessLabel(
          now.subtract(const Duration(hours: 25)),
          false,
          now,
          source: 'Truncgil',
          language: Language.en,
        ),
        '⚠ Offline – last rate 1 day ago',
      );
      expect(
        rateFreshnessLabel(
          now.subtract(const Duration(hours: 72)),
          false,
          now,
          source: 'Truncgil',
          language: Language.en,
        ),
        '⚠ Offline – last rate 3 days ago',
      );
    });

    test('formats fallback labels in TR and EN', () {
      final now = DateTime(2026, 5, 10, 14, 0);
      expect(
        rateFreshnessLabel(
          now,
          true,
          now,
          source: 'offline',
          language: Language.tr,
        ),
        '⚠ Tahmini kur kullanılıyor',
      );
      expect(
        rateFreshnessLabel(
          now,
          true,
          now,
          source: 'offline',
          language: Language.en,
        ),
        '⚠ Using estimated rates',
      );
    });
  });

  group('formatSettingsLastUpdate', () {
    test('formats same-day timestamp without date', () {
      final now = DateTime(2026, 5, 10, 16, 0);
      final lastUpdate = DateTime(2026, 5, 10, 9, 5);
      expect(
        formatSettingsLastUpdate(
          lastUpdate,
          false,
          now,
          source: 'Truncgil',
          language: Language.tr,
        ),
        'Son Güncelleme: 09:05 · Truncgil',
      );
      expect(
        formatSettingsLastUpdate(
          lastUpdate,
          false,
          now,
          source: 'GenelPara',
          language: Language.en,
        ),
        'Last Sync: 09:05 · GenelPara',
      );
    });

    test('formats different-day timestamp with dd.MM.yyyy HH:mm', () {
      final now = DateTime(2026, 5, 10, 16, 0);
      final lastUpdate = DateTime(2026, 5, 8, 9, 5);
      expect(
        formatSettingsLastUpdate(
          lastUpdate,
          false,
          now,
          source: 'Truncgil',
          language: Language.tr,
        ),
        'Son Güncelleme: 08.05.2026 09:05 · Truncgil',
      );
      expect(
        formatSettingsLastUpdate(
          lastUpdate,
          false,
          now,
          source: 'GenelPara',
          language: Language.en,
        ),
        'Last Sync: 08.05.2026 09:05 · GenelPara',
      );
    });

    test('hides unknown source in settings label', () {
      final now = DateTime(2026, 5, 10, 16, 0);
      final lastUpdate = DateTime(2026, 5, 10, 9, 5);
      expect(
        formatSettingsLastUpdate(
          lastUpdate,
          false,
          now,
          source: 'unknown',
          language: Language.tr,
        ),
        'Son Güncelleme: 09:05',
      );
    });

    test('formats fallback settings label in TR and EN', () {
      final now = DateTime(2026, 5, 10, 16, 0);
      expect(
        formatSettingsLastUpdate(
          now,
          true,
          now,
          source: 'offline',
          language: Language.tr,
        ),
        'Son Güncelleme: Tahmini kur (Çevrimdışı)',
      );
      expect(
        formatSettingsLastUpdate(
          now,
          true,
          now,
          source: 'offline',
          language: Language.en,
        ),
        'Last Sync: Estimated rates (Offline)',
      );
    });
  });

  group('primaryRateFrom', () {
    final now = DateTime(2026, 5, 10, 14, 0);

    test('returns null for empty list', () {
      expect(primaryRateFrom([]), isNull);
    });

    test('prefers GOLD rate when present', () {
      final usd = ExchangeRateModel(
        currencyCode: 'USD',
        currencyName: 'USD',
        buyingPrice: 38,
        sellingPrice: 38,
        lastUpdate: now,
      );
      final gold = ExchangeRateModel(
        currencyCode: 'GOLD',
        currencyName: 'GOLD',
        buyingPrice: 4000,
        sellingPrice: 4000,
        lastUpdate: now,
      );
      expect(primaryRateFrom([usd, gold]), same(gold));
    });

    test('falls back to first rate if GOLD is absent', () {
      final usd = ExchangeRateModel(
        currencyCode: 'USD',
        currencyName: 'USD',
        buyingPrice: 38,
        sellingPrice: 38,
        lastUpdate: now,
      );
      final eur = ExchangeRateModel(
        currencyCode: 'EUR',
        currencyName: 'EUR',
        buyingPrice: 42,
        sellingPrice: 42,
        lastUpdate: now,
      );
      expect(primaryRateFrom([usd, eur]), same(usd));
    });
  });

  group('ExchangeRateModel', () {
    test('uses default source and isFallback when omitted', () {
      final model = ExchangeRateModel(
        currencyCode: 'USD',
        currencyName: 'USD',
        buyingPrice: 38.5,
        sellingPrice: 38.5,
        lastUpdate: DateTime(2026, 5, 10, 12, 0),
      );
      expect(model.source, 'unknown');
      expect(model.isFallback, isFalse);
    });

    test('fromJson forwards source, isFallback, and lastUpdate', () {
      final fixedTime = DateTime(2026, 5, 10, 12, 30);
      final model = ExchangeRateModel.fromJson(
        {'alis': '4000.5', 'satis': '4010.0'},
        'GOLD',
        'Gram Altın',
        source: 'GenelPara',
        isFallback: false,
        lastUpdate: fixedTime,
      );
      expect(model.buyingPrice, 4000.5);
      expect(model.sellingPrice, 4010.0);
      expect(model.source, 'GenelPara');
      expect(model.isFallback, isFalse);
      expect(model.lastUpdate, fixedTime);
    });
  });
}
