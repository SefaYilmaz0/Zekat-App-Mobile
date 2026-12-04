import '../../../core/domain/app_state.dart';
import '../../../core/domain/enums.dart';
import '../../../core/constants/currency_constants.dart';
import '../../assets/domain/asset_model.dart';
import '../../exchange_rates/domain/exchange_rate_model.dart';
import 'calculation_result.dart';
import 'livestock_zakat.dart';

class ZakatCalculatorService {
  CalculationResult calculate({
    required AppState appState,
    required List<AssetModel> assets,
    required double goldRate,
    required double silverRate,
    required List<ExchangeRateModel> exchangeRates,
  }) {
    final effectiveGoldRate = goldRate > 0 ? goldRate : CurrencyConstants.defaultGoldRate;
    final effectiveSilverRate = silverRate > 0 ? silverRate : CurrencyConstants.defaultSilverRate;
    final conversionRate = CurrencyConstants.getConversionRate(appState.currency, exchangeRates);

    double totalZakatableAssets = 0; // Zekata tabi altın, gümüş, nakit ve ticaret malları
    double totalDebts = 0; // Toplam borçlar
    double deductibleDebts = 0; // Matrahtan düşülebilir borçlar (kısa vadeli / vadesi gelmiş)
    double agricultureZakat = 0;
    double saimeLivestockZakat = 0;
    double totalDisplayAssets = 0;
    double exemptJewelry = 0;

    for (var asset in assets) {
      // Varlığın o anki canlı piyasa kurlarıyla dinamik TRY değeri
      final assetValueTRY = CurrencyConstants.calculateDynamicAssetValueTRY(
        asset: asset,
        goldRate: effectiveGoldRate,
        silverRate: effectiveSilverRate,
        exchangeRates: exchangeRates,
      );

      if (asset.category == AssetCategory.debt) {
        totalDebts += assetValueTRY;
        // Fıkıh kuralı: Sadece vadesi gelmiş veya 1 yıl içinde ödenecek kısa vadeli borçlar düşülür.
        // Geriye dönük uyumluluk için varsayılan true kabul edilir.
        final isShortTerm = asset.details?['isShortTerm'] != false;
        if (isShortTerm) {
          deductibleDebts += assetValueTRY;
        }
      } else if (asset.category == AssetCategory.agriculture) {
        totalDisplayAssets += assetValueTRY;
        // Hanefi dışı mezheplerde 5 vesk (653 kg) altındaki mahsulden öşür alınmaz.
        final rawKg = asset.details?['quantityKg'];
        final quantityKg = rawKg is num
            ? rawKg.toDouble()
            : double.tryParse(rawKg?.toString() ?? '');
        if (appState.sect != Sect.hanefi && quantityKg != null && quantityKg < 653.0) {
          continue;
        }
        // Tarım ürünleri (Öşür) kendi içinde hesaplanır, genel havuza katılmaz.
        final irrigation = asset.details?['irrigationType'] ?? 'natural';
        final rate = irrigation == 'natural' ? 0.10 : 0.05;
        agricultureZakat += assetValueTRY * rate;
      } else if (asset.category == AssetCategory.livestock) {
        totalDisplayAssets += assetValueTRY;
        final isTrade = asset.details?['isTrade'] == 'true' || asset.details?['isTrade'] == true;
        if (isTrade) {
          totalZakatableAssets += assetValueTRY;
        } else {
          // Saime Hayvan Hesabı
          final type = asset.details?['livestockType']?.toString() ?? '';
          final quantity = int.tryParse(asset.details?['quantity']?.toString() ?? '0') ?? 0;
          final unitPrice = double.tryParse(asset.details?['unitPrice']?.toString() ?? '0') ?? 0.0;

          final livestockResult = calculateLivestockZakat(
            type: type,
            quantity: quantity,
            unitPrice: unitPrice,
          );
          saimeLivestockZakat += livestockResult.value;
        }
      } else {
        // Altın, Gümüş, Nakit, Alacaklar
        totalDisplayAssets += assetValueTRY;

        // Ziynet eşyası muafiyeti kontrolü:
        // Şafii, Maliki ve Hanbeli mezheplerinde kadının kullanımındaki ziynet eşyası zekata tabi değildir.
        if ((asset.category == AssetCategory.gold || asset.category == AssetCategory.silver) &&
            asset.details?['isJewelry'] == true &&
            appState.sect != Sect.hanefi) {
          exemptJewelry += assetValueTRY;
          continue;
        }

        totalZakatableAssets += assetValueTRY;
      }
    }

    // Fıkıh kuralı: Hanefi, Maliki ve Hanbeli mezheplerinde borçlar nakit/altın/gümüş nisap hesabından düşülür.
    // Şafii mezhebinde ise elde mevcut zekata tabi varlıklardan borç düşülmez.
    final appliedDeductedDebts = appState.sect != Sect.safi ? deductibleDebts : 0.0;
    double netZakatableAmount = totalZakatableAssets - appliedDeductedDebts;

    if (netZakatableAmount < 0) {
      netZakatableAmount = 0;
    }

    // Nisab Eşiği Belirleme (Altın: 80.18 gr, Gümüş: 561 gr)
    final nisabThreshold = appState.nisabType == NisabType.silver
        ? 561.0 * effectiveSilverRate
        : 80.18 * effectiveGoldRate;
    final isNisabReached = netZakatableAmount >= nisabThreshold;

    double wealthZakat = 0;

    // Altın, gümüş, para ve ticaret mallarının zekatı (%2.5 / 1/40)
    if (isNisabReached) {
      wealthZakat = netZakatableAmount * 0.025;
      if (wealthZakat < 0.0) {
        wealthZakat = 0.0;
      }
    }

    // Tarım ve Saime Hayvan zekatları kendi fıkhi oranlarına tabidir ve doğrudan eklenir
    final zakatToPay = wealthZakat + agricultureZakat + saimeLivestockZakat;

    return CalculationResult(
      totalAssets: totalDisplayAssets / conversionRate,
      totalDebts: totalDebts / conversionRate,
      netZakatableAmount: netZakatableAmount / conversionRate,
      nisabThreshold: nisabThreshold / conversionRate,
      isNisabReached: isNisabReached,
      zakatToPay: zakatToPay / conversionRate,
      wealthZakat: wealthZakat / conversionRate,
      agricultureZakat: agricultureZakat / conversionRate,
      livestockZakat: saimeLivestockZakat / conversionRate,
      zakatableAssets: totalZakatableAssets / conversionRate,
      deductedDebts: appliedDeductedDebts / conversionRate,
      exemptJewelry: exemptJewelry / conversionRate,
      goldRate: effectiveGoldRate / conversionRate,
      silverRate: effectiveSilverRate / conversionRate,
      conversionRate: conversionRate,
    );
  }
}
