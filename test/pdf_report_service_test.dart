import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:zekat_app_mobile/core/domain/app_state.dart';
import 'package:zekat_app_mobile/core/domain/enums.dart';
import 'package:zekat_app_mobile/features/assets/domain/asset_model.dart';
import 'package:zekat_app_mobile/features/calculator/domain/calculation_result.dart';
import 'package:zekat_app_mobile/features/summary/services/pdf_report_service.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('zekat_pdf_test_');
    Hive.init(tempDir.path);
    await Hive.openBox('settings');
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('PdfReportService', () {
    test('buildPdfTheme configures base, bold, italic, boldItalic and fallback', () {
      final base = pw.Font.courier();
      final bold = pw.Font.courierBold();
      final italic = pw.Font.courierOblique();
      final boldItalic = pw.Font.courierBoldOblique();

      final theme = PdfReportService.buildPdfTheme(
        base: base,
        bold: bold,
        italic: italic,
        boldItalic: boldItalic,
      );

      expect(theme.defaultTextStyle.font, equals(base));
      expect(theme.defaultTextStyle.fontNormal, equals(base));
      expect(theme.defaultTextStyle.fontBold, equals(bold));
      expect(theme.defaultTextStyle.fontItalic, equals(italic));
      expect(theme.defaultTextStyle.fontBoldItalic, equals(boldItalic));
      expect(theme.defaultTextStyle.fontFallback, contains(base));
    });

    test('generateReport produces valid PDF bytes offline for Hanefi and Safi', () async {
      final base = pw.Font.helvetica();
      final bold = pw.Font.helveticaBold();
      final italic = pw.Font.helveticaOblique();
      final boldItalic = pw.Font.helveticaBoldOblique();

      final assets = [
        AssetModel(
          id: '1',
          name: 'Trade Stock',
          category: AssetCategory.trade,
          value: 20000,
          details: {'currency': 'USD'},
        ),
        AssetModel(
          id: '2',
          name: 'Short Term Debt',
          category: AssetCategory.debt,
          value: 2000,
          details: {'currency': 'USD', 'isShortTerm': true},
        ),
      ];

      final calc = CalculationResult(
        totalAssets: 20000,
        totalDebts: 2000,
        netZakatableAmount: 18000,
        nisabThreshold: 10000,
        isNisabReached: true,
        zakatToPay: 450,
        goldRate: 100,
        silverRate: 1.5,
        conversionRate: 1.0,
      );

      for (final sect in [Sect.hanefi, Sect.safi]) {
        final appState = AppState(
          sect: sect,
          currency: AppCurrency.usd,
          isDark: false,
          language: Language.en,
          onboardingComplete: true,
          nisabType: NisabType.gold,
        );

        final bytes = await PdfReportService.generateReport(
          calc: calc,
          assets: assets,
          appState: appState,
          isTr: false,
          baseFont: base,
          boldFont: bold,
          italicFont: italic,
          boldItalicFont: boldItalic,
        );

        expect(bytes, isNotEmpty);
        expect(String.fromCharCodes(bytes.take(5)), equals('%PDF-'));
      }
    });
  });
}
