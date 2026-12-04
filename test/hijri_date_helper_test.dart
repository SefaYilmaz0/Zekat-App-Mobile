import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:zekat_app_mobile/core/utils/hijri_date_helper.dart';

void main() {
  group('HijriDateHelper.clampHijriDay', () {
    test('clamps day 30 to 29 in 29-day months and keeps 30 in 30-day months', () {
      int? monthWith29;
      int? monthWith30;
      const year = 1447;

      for (int m = 1; m <= 12; m++) {
        final days = HijriDateHelper.getDaysInHijriMonth(year, m);
        expect(days, anyOf(29, 30));
        if (days == 29 && monthWith29 == null) monthWith29 = m;
        if (days == 30 && monthWith30 == null) monthWith30 = m;
      }

      expect(monthWith29, isNotNull);
      expect(monthWith30, isNotNull);

      expect(HijriDateHelper.clampHijriDay(year, monthWith29!, 30), 29);
      expect(HijriDateHelper.clampHijriDay(year, monthWith30!, 30), 30);
      expect(HijriDateHelper.clampHijriDay(year, monthWith29, 0), 1);
      expect(HijriDateHelper.clampHijriDay(year, monthWith29, -5), 1);
    });
  });

  group('HijriDateHelper.getNextZakatDate and getDaysUntilNextZakat', () {
    test('clamps day 30 across all 12 months in 1447 and 1448 without overflowing to next month', () {
      for (final refHijriYear in [1447, 1448]) {
        final refDate = HijriCalendar().hijriToGregorian(refHijriYear, 1, 1);

        for (int month = 1; month <= 12; month++) {
          final nextDate = HijriDateHelper.getNextZakatDate(
            month,
            30,
            referenceDate: refDate,
          );
          expect(nextDate, isNotNull);

          final resultHijri = HijriCalendar.fromDate(nextDate!);
          final expectedDaysInMonth = HijriDateHelper.getDaysInHijriMonth(
            resultHijri.hYear,
            month,
          );
          expect(resultHijri.hMonth, month);
          expect(resultHijri.hDay, expectedDaysInMonth);
        }
      }
    });

    test('handles before, on (including clamped 29th for 30th), and after anniversary', () {
      int? month29In1447;
      for (int m = 2; m <= 12; m++) {
        if (HijriDateHelper.getDaysInHijriMonth(1447, m) == 29) {
          month29In1447 = m;
          break;
        }
      }
      expect(month29In1447, isNotNull);
      final targetMonth = month29In1447!;
      final calendar = HijriCalendar();

      // 5 days before the 29th (24th of the month)
      final beforeRef = calendar.hijriToGregorian(1447, targetMonth, 24);
      final beforeNext = HijriDateHelper.getNextZakatDate(
        targetMonth,
        30,
        referenceDate: beforeRef,
      );
      expect(beforeNext, isNotNull);
      final beforeHijri = HijriCalendar.fromDate(beforeNext!);
      expect(beforeHijri.hYear, 1447);
      expect(beforeHijri.hMonth, targetMonth);
      expect(beforeHijri.hDay, 29);
      expect(
        HijriDateHelper.getDaysUntilNextZakat(
          targetMonth,
          30,
          referenceDate: beforeRef,
        ),
        5,
      );

      // Exact anniversary day (29th when user selected 30th) -> 0 days left
      final onRef = calendar.hijriToGregorian(1447, targetMonth, 29);
      expect(
        HijriDateHelper.getDaysUntilNextZakat(
          targetMonth,
          30,
          referenceDate: onRef,
        ),
        0,
      );

      // 1 day after anniversary -> rolls over to 1448 with day clamped to 1448's month length
      final afterRef = onRef.add(const Duration(days: 1));
      final afterNext = HijriDateHelper.getNextZakatDate(
        targetMonth,
        30,
        referenceDate: afterRef,
      );
      expect(afterNext, isNotNull);
      final afterHijri = HijriCalendar.fromDate(afterNext!);
      expect(afterHijri.hYear, 1448);
      expect(afterHijri.hMonth, targetMonth);
      expect(
        afterHijri.hDay,
        HijriDateHelper.getDaysInHijriMonth(1448, targetMonth),
      );
      final daysAfter = HijriDateHelper.getDaysUntilNextZakat(
        targetMonth,
        30,
        referenceDate: afterRef,
      );
      expect(daysAfter, isNotNull);
      expect(daysAfter!, greaterThan(340));
    });

    test('returns null for null or out-of-range inputs', () {
      expect(HijriDateHelper.getNextZakatDate(null, 15), isNull);
      expect(HijriDateHelper.getNextZakatDate(9, null), isNull);
      expect(HijriDateHelper.getNextZakatDate(0, 15), isNull);
      expect(HijriDateHelper.getNextZakatDate(13, 15), isNull);
      expect(HijriDateHelper.getNextZakatDate(9, 0), isNull);
      expect(HijriDateHelper.getDaysUntilNextZakat(null, null), isNull);
    });
  });
}
