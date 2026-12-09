import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zekat_app_mobile/core/presentation/widgets/update_ready_dialog.dart';
import 'package:zekat_app_mobile/core/theme.dart';

void main() {
  group('SnackBar Theme Contrast', () {
    test('lightTheme and darkTheme provide high-contrast floating SnackBar action colors', () {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        expect(theme.snackBarTheme.backgroundColor, isNotNull);
        expect(theme.snackBarTheme.actionTextColor, AppColors.primary);
        expect(
          theme.snackBarTheme.actionTextColor,
          isNot(equals(theme.snackBarTheme.backgroundColor)),
        );
        expect(theme.snackBarTheme.behavior, SnackBarBehavior.floating);
        expect(theme.colorScheme.inversePrimary, AppColors.primary);
        expect(
          theme.colorScheme.inverseSurface,
          isNot(equals(theme.colorScheme.inversePrimary)),
        );
      }
    });
  });

  group('UpdateReadyDialog', () {
    testWidgets('shows Turkish labels and returns true when Install & Restart is tapped', (tester) async {
      bool? result;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await UpdateReadyDialog.show(context, isTr: true);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Güncelleme Hazır'), findsOneWidget);
      expect(find.text('Şimdi Kur ve Başlat'), findsOneWidget);
      expect(find.text('Daha Sonra'), findsOneWidget);

      await tester.tap(find.text('Şimdi Kur ve Başlat'));
      await tester.pumpAndSettle();

      expect(result, isTrue);
    });

    testWidgets('shows English labels and returns false when Later is tapped', (tester) async {
      bool? result;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await UpdateReadyDialog.show(context, isTr: false);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Update Ready'), findsOneWidget);
      expect(find.text('Install & Restart'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);

      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();

      expect(result, isFalse);
    });
  });
}
