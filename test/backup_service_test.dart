import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zekat_app_mobile/core/domain/app_state.dart';
import 'package:zekat_app_mobile/core/domain/enums.dart';
import 'package:zekat_app_mobile/core/services/backup_service.dart';
import 'package:zekat_app_mobile/features/assets/domain/asset_model.dart';
import 'package:zekat_app_mobile/features/history/domain/history_model.dart';

void main() {
  group('BackupService', () {
    test('round-trips AppState, settings, trade/cash assets, and history records', () {
      final appState = AppState(
        sect: Sect.maliki,
        currency: AppCurrency.usd,
        isDark: true,
        language: Language.en,
        onboardingComplete: true,
        nisabType: NisabType.silver,
      );

      final assets = [
        AssetModel(
          id: 'asset-trade-1',
          name: 'BIST Portfolio',
          category: AssetCategory.trade,
          value: 250000.0,
          previousValue: 200000.0,
          description: 'Equity funds',
          details: {
            'currency': 'TRY',
            'originalAmount': '250000',
            'isShortTerm': true,
          },
        ),
        AssetModel(
          id: 'asset-gold-1',
          name: '24K Gram Altın',
          category: AssetCategory.gold,
          value: 684800.0,
          details: {
            'goldType': 'Gram',
            'purity': '24',
            'quantity': '100',
            'isJewelry': false,
          },
        ),
      ];

      final history = [
        HistoryModel(
          id: 1700000000000,
          period: 'Zakat Payment',
          gregorian: 'May 2026',
          amount: 1250.5,
          currency: 'USD',
          status: 'paid',
          assetCount: 2,
          date: '2026-05-10T12:00:00.000',
          assets: [assets.first.clone()],
          liabilities: const [],
          hijriDate: 'Dhul Qadah 1447',
          totalAssets: 50000.0,
          totalDebts: 0.0,
          netZakatableAmount: 50000.0,
          nisabThreshold: 11000.0,
          paymentMethod: 'record_only',
          periodKey: 'havl-1447',
        ),
      ];

      final settings = {
        'zakat_hijri_month': 9,
        'zakat_hijri_day': 15,
        'notifications_enabled': true,
        'currency_format': 'us',
        'ignored_unknown_key': 'should_not_leak',
      };

      final exportedAt = DateTime(2026, 12, 4, 11, 0);
      final jsonStr = BackupService.encodeToJson(
        appState: appState,
        assets: assets,
        history: history,
        settings: settings,
        exportedAt: exportedAt,
      );

      final decoded = BackupService.decodeFromJson(jsonStr);
      expect(decoded.version, 1);
      expect(decoded.exportedAt, exportedAt);

      expect(decoded.appState.sect, Sect.maliki);
      expect(decoded.appState.currency, AppCurrency.usd);
      expect(decoded.appState.isDark, isTrue);
      expect(decoded.appState.language, Language.en);
      expect(decoded.appState.onboardingComplete, isTrue);
      expect(decoded.appState.nisabType, NisabType.silver);

      expect(decoded.settings['zakat_hijri_month'], 9);
      expect(decoded.settings['zakat_hijri_day'], 15);
      expect(decoded.settings['notifications_enabled'], isTrue);
      expect(decoded.settings['currency_format'], 'us');
      expect(decoded.settings.containsKey('ignored_unknown_key'), isFalse);

      expect(decoded.assets.length, 2);
      expect(decoded.assets[0].id, 'asset-trade-1');
      expect(decoded.assets[0].name, 'BIST Portfolio');
      expect(decoded.assets[0].category, AssetCategory.trade);
      expect(decoded.assets[0].value, 250000.0);
      expect(decoded.assets[0].previousValue, 200000.0);
      expect(decoded.assets[0].description, 'Equity funds');
      expect(decoded.assets[0].details?['originalAmount'], '250000');

      expect(decoded.history.length, 1);
      expect(decoded.history[0].periodKey, 'havl-1447');
      expect(decoded.history[0].paymentMethod, 'record_only');
      expect(decoded.history[0].assets.length, 1);
      expect(decoded.history[0].assets[0].category, AssetCategory.trade);
    });

    test('throws FormatException for malformed, unsupported, or incomplete backups', () {
      expect(
        () => BackupService.decodeFromJson('not json'),
        throwsFormatException,
      );

      expect(
        () => BackupService.decodeFromJson('[]'),
        throwsFormatException,
      );

      expect(
        () => BackupService.decodeFromJson(
          jsonEncode({
            'version': 2,
            'appState': {},
            'assets': [],
            'history': [],
          }),
        ),
        throwsFormatException,
      );

      expect(
        () => BackupService.decodeFromJson(
          jsonEncode({
            'version': 1,
            'assets': [],
            'history': [],
          }),
        ),
        throwsFormatException,
      );

      expect(
        () => BackupService.decodeFromJson(
          jsonEncode({
            'version': 1,
            'appState': {
              'sect': 'hanefi',
              'currency': 'tryCurrency',
              'isDark': false,
              'language': 'tr',
              'onboardingComplete': true,
              'nisabType': 'gold',
            },
            'assets': [
              {
                'id': '1',
                'name': 'Bad Asset',
                'category': 'unknown_category',
                'value': 100,
              },
            ],
            'history': [],
          }),
        ),
        throwsFormatException,
      );
    });
  });
}
