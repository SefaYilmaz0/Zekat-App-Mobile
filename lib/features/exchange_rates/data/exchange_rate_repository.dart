import 'package:dio/dio.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../../core/constants/currency_constants.dart';
import '../domain/exchange_rate_model.dart';

abstract class ExchangeRateService {
  Future<List<ExchangeRateModel>> fetchRates();
}

// 1. Servis: Truncgil API (Altın, Gümüş ve Döviz - Birincil ve Aktif)
class TruncgilService implements ExchangeRateService {
  final Dio dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 5)));

  @override
  Future<List<ExchangeRateModel>> fetchRates() async {
    try {
      final response = await dio.get('https://finans.truncgil.com/today.json');
      final data = response.data as Map<String, dynamic>;

      double parseDouble(dynamic val) {
        if (val == null) return 0.0;
        final clean = val.toString().replaceAll('.', '').replaceAll(',', '.');
        return double.tryParse(clean) ?? 0.0;
      }

      final now = DateTime.now();
      final results = <ExchangeRateModel>[];

      final usd = parseDouble(data['USD']?['Alış']);
      if (usd > 0) {
        results.add(ExchangeRateModel(
          currencyCode: 'USD',
          currencyName: 'Amerikan Doları',
          buyingPrice: usd,
          sellingPrice: usd,
          lastUpdate: now,
          source: 'Truncgil',
        ));
      }

      final eur = parseDouble(data['EUR']?['Alış']);
      if (eur > 0) {
        results.add(ExchangeRateModel(
          currencyCode: 'EUR',
          currencyName: 'Euro',
          buyingPrice: eur,
          sellingPrice: eur,
          lastUpdate: now,
          source: 'Truncgil',
        ));
      }

      final gold = parseDouble(data['gram-altin']?['Alış']);
      if (gold > 0) {
        results.add(ExchangeRateModel(
          currencyCode: 'GOLD',
          currencyName: 'Gram Altın',
          buyingPrice: gold,
          sellingPrice: gold,
          lastUpdate: now,
          source: 'Truncgil',
        ));
      }

      final silver = parseDouble(data['gumus']?['Alış']);
      if (silver > 0) {
        results.add(ExchangeRateModel(
          currencyCode: 'SILVER',
          currencyName: 'Gram Gümüş',
          buyingPrice: silver,
          sellingPrice: silver,
          lastUpdate: now,
          source: 'Truncgil',
        ));
      }

      return results;
    } catch (e) {
      return [];
    }
  }
}

// 2. Servis: GenelPara API (Yedek Servis)
class GenelParaService implements ExchangeRateService {
  final Dio dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 5)));

  @override
  Future<List<ExchangeRateModel>> fetchRates() async {
    try {
      final response = await dio.get(
        'https://api.genelpara.com/embed/para-birimleri.json',
        options: Options(
          headers: {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
          },
        ),
      );
      final data = response.data as Map<String, dynamic>;

      final now = DateTime.now();
      final entries = <ExchangeRateModel>[];
      void addIfValid(dynamic raw, String code, String name) {
        if (raw is Map<String, dynamic>) {
          final parsed = ExchangeRateModel.fromJson(
            raw,
            code,
            name,
            source: 'GenelPara',
            lastUpdate: now,
          );
          if (parsed.buyingPrice > 0) {
            entries.add(parsed);
          }
        }
      }

      addIfValid(data['USD'], 'USD', 'Amerikan Doları');
      addIfValid(data['EUR'], 'EUR', 'Euro');
      addIfValid(data['GA'], 'GOLD', 'Gram Altın');
      addIfValid(data['GUMUS'], 'SILVER', 'Gram Gümüş');

      return entries;
    } catch (e) {
      return [];
    }
  }
}

class ExchangeRateRepository {
  static const _requiredCodes = {'GOLD', 'SILVER', 'USD', 'EUR'};

  final List<ExchangeRateService> services;

  ExchangeRateRepository({List<ExchangeRateService>? services})
    : services = services ?? [TruncgilService(), GenelParaService()];

  bool _isCompleteValidSet(List<ExchangeRateModel> rates) {
    for (final code in _requiredCodes) {
      final match = rates.where((r) => r.currencyCode == code && r.buyingPrice > 0);
      if (match.isEmpty) return false;
    }
    return true;
  }

  Future<List<ExchangeRateModel>> getRates() async {
    final box = Hive.box<ExchangeRateModel>('exchange_rates');

    for (final service in services) {
      try {
        final rates = await service.fetchRates();
        if (_isCompleteValidSet(rates)) {
          // Yalnızca tüm kurlar eksiksiz ve > 0 ise önbelleğe yaz
          for (var rate in rates) {
            await box.put(rate.currencyCode, rate);
          }
          return rates;
        }
      } catch (_) {}
    }

    // Servisler başarısız olursa yerel önbellekten mevcut zaman damgasıyla oku
    if (box.isNotEmpty) {
      return box.values.toList();
    }

    // Hem ağ yoksa hem önbellek boşsa taban değerleri önbelleğe yazmadan döndür
    final fallbackNow = DateTime.now();
    return [
      ExchangeRateModel(
        currencyCode: 'USD',
        currencyName: 'Amerikan Doları',
        buyingPrice: CurrencyConstants.defaultUsdRate,
        sellingPrice: CurrencyConstants.defaultUsdRate,
        lastUpdate: fallbackNow,
        source: 'offline',
        isFallback: true,
      ),
      ExchangeRateModel(
        currencyCode: 'EUR',
        currencyName: 'Euro',
        buyingPrice: CurrencyConstants.defaultEurRate,
        sellingPrice: CurrencyConstants.defaultEurRate,
        lastUpdate: fallbackNow,
        source: 'offline',
        isFallback: true,
      ),
      ExchangeRateModel(
        currencyCode: 'GOLD',
        currencyName: 'Gram Altın',
        buyingPrice: CurrencyConstants.defaultGoldRate,
        sellingPrice: CurrencyConstants.defaultGoldRate,
        lastUpdate: fallbackNow,
        source: 'offline',
        isFallback: true,
      ),
      ExchangeRateModel(
        currencyCode: 'SILVER',
        currencyName: 'Gram Gümüş',
        buyingPrice: CurrencyConstants.defaultSilverRate,
        sellingPrice: CurrencyConstants.defaultSilverRate,
        lastUpdate: fallbackNow,
        source: 'offline',
        isFallback: true,
      ),
    ];
  }
}
