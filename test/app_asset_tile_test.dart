import 'package:flutter_test/flutter_test.dart';
import 'package:zekat_app_mobile/core/presentation/widgets/app_asset_tile.dart';
import 'package:zekat_app_mobile/features/assets/domain/asset_model.dart';

void main() {
  group('AppAssetTile.getCategoryLabel', () {
    test('returns localized Turkish labels for all AssetCategory values', () {
      expect(AppAssetTile.getCategoryLabel(AssetCategory.gold, isTr: true), 'ALTIN');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.silver, isTr: true), 'GÜMÜŞ');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.cash, isTr: true), 'NAKİT');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.receivable, isTr: true), 'ALACAK');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.debt, isTr: true), 'BORÇ');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.livestock, isTr: true), 'HAYVANCILIK');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.agriculture, isTr: true), 'TARIM');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.trade, isTr: true), 'TİCARİ MAL');
    });

    test('returns English labels for all AssetCategory values', () {
      expect(AppAssetTile.getCategoryLabel(AssetCategory.gold, isTr: false), 'GOLD');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.silver, isTr: false), 'SILVER');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.cash, isTr: false), 'CASH');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.receivable, isTr: false), 'RECEIVABLE');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.debt, isTr: false), 'DEBT');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.livestock, isTr: false), 'LIVESTOCK');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.agriculture, isTr: false), 'AGRICULTURE');
      expect(AppAssetTile.getCategoryLabel(AssetCategory.trade, isTr: false), 'TRADE');
    });
  });
}
