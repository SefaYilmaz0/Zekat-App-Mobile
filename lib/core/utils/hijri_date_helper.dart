import 'package:hijri/hijri_calendar.dart';
import '../domain/enums.dart';

class HijriDateHelper {
  /// Miladi -> Hicri dönüştürücü
  static HijriCalendar fromGregorian(DateTime date) {
    return HijriCalendar.fromDate(date);
  }

  /// Formatlı Hicri tarih string (örn: "12 Muharrem 1448 H")
  static String formatHijri(DateTime date, Language language) {
    final hijri = HijriCalendar.fromDate(date);
    final isTr = language == Language.tr;
    final months = isTr
        ? [
            'Muharrem',
            'Safer',
            'Rebiülevvel',
            'Rebiülahir',
            'Cemaziyelevvel',
            'Cemaziyelahir',
            'Recep',
            'Şaban',
            'Ramazan',
            'Şevval',
            'Zilkade',
            'Zilhicce'
          ]
        : [
            'Muharram',
            'Safar',
            'Rabi al-Awwal',
            'Rabi al-Thani',
            'Jumada al-Ula',
            'Jumada al-Thani',
            'Rajab',
            'Shaban',
            'Ramadan',
            'Shawwal',
            'Dhul Qadah',
            'Dhul Hijjah'
          ];

    final monthName = (hijri.hMonth >= 1 && hijri.hMonth <= 12)
        ? months[hijri.hMonth - 1]
        : '';

    return '${hijri.hDay} $monthName ${hijri.hYear} H';
  }

  /// Kısa format (örn: "Muharrem 1448")
  static String formatHijriMonthYear(DateTime date, Language language) {
    final hijri = HijriCalendar.fromDate(date);
    final isTr = language == Language.tr;
    final months = isTr
        ? [
            'Muharrem',
            'Safer',
            'Rebiülevvel',
            'Rebiülahir',
            'Cemaziyelevvel',
            'Cemaziyelahir',
            'Recep',
            'Şaban',
            'Ramazan',
            'Şevval',
            'Zilkade',
            'Zilhicce'
          ]
        : [
            'Muharram',
            'Safar',
            'Rabi al-Awwal',
            'Rabi al-Thani',
            'Jumada al-Ula',
            'Jumada al-Thani',
            'Rajab',
            'Shaban',
            'Ramadan',
            'Shawwal',
            'Dhul Qadah',
            'Dhul Hijjah'
          ];

    final monthName = (hijri.hMonth >= 1 && hijri.hMonth <= 12)
        ? months[hijri.hMonth - 1]
        : '';

    return '$monthName ${hijri.hYear}';
  }

  /// Verilen Hicri yıl ve ayın gün sayısını (29 veya 30) döner.
  static int getDaysInHijriMonth(int hYear, int hMonth) {
    return HijriCalendar().getDaysInMonth(hYear, hMonth);
  }

  /// Seçilen günü ilgili Hicri ayın gerçek gün sayısına sabitler.
  static int clampHijriDay(int hYear, int hMonth, int hDay) {
    final maxDay = getDaysInHijriMonth(hYear, hMonth);
    return hDay.clamp(1, maxDay);
  }

  /// Seçilen ay ve güne göre bir sonraki Zekat yıl dönümünü (Miladi) döner.
  static DateTime? getNextZakatDate(
    int? hMonth,
    int? hDay, {
    DateTime? referenceDate,
  }) {
    if (hMonth == null ||
        hDay == null ||
        hMonth < 1 ||
        hMonth > 12 ||
        hDay < 1) {
      return null;
    }
    try {
      final today = referenceDate != null
          ? HijriCalendar.fromDate(referenceDate)
          : HijriCalendar.now();
      final calendar = HijriCalendar();
      final effectiveDayThisYear = hDay.clamp(
        1,
        calendar.getDaysInMonth(today.hYear, hMonth),
      );
      int targetYear = today.hYear;

      // Eğer seçilen tarih bu yıl için geçmişse, bir sonraki yıla at
      if (hMonth < today.hMonth ||
          (hMonth == today.hMonth && effectiveDayThisYear < today.hDay)) {
        targetYear++;
      }

      final clampedDay = hDay.clamp(
        1,
        calendar.getDaysInMonth(targetYear, hMonth),
      );

      return calendar.hijriToGregorian(targetYear, hMonth, clampedDay);
    } catch (_) {
      return null;
    }
  }

  /// Kalan gün sayısını hesaplar
  static int? getDaysUntilNextZakat(
    int? hMonth,
    int? hDay, {
    DateTime? referenceDate,
  }) {
    final nextDate = getNextZakatDate(
      hMonth,
      hDay,
      referenceDate: referenceDate,
    );
    if (nextDate == null) return null;

    final base = referenceDate ?? DateTime.now();
    final todayStart = DateTime(base.year, base.month, base.day);
    final targetStart = DateTime(nextDate.year, nextDate.month, nextDate.day);

    return targetStart.difference(todayStart).inDays;
  }

  /// Ay adını getirir
  static String getHijriMonthName(int monthIndex, Language language) {
    final isTr = language == Language.tr;
    final months = isTr
        ? ['Muharrem', 'Safer', 'Rebiülevvel', 'Rebiülahir', 'Cemaziyelevvel', 'Cemaziyelahir', 'Recep', 'Şaban', 'Ramazan', 'Şevval', 'Zilkade', 'Zilhicce']
        : ['Muharram', 'Safar', 'Rabi al-Awwal', 'Rabi al-Thani', 'Jumada al-Ula', 'Jumada al-Thani', 'Rajab', 'Shaban', 'Ramadan', 'Shawwal', 'Dhul Qadah', 'Dhul Hijjah'];

    if (monthIndex >= 1 && monthIndex <= 12) {
      return months[monthIndex - 1];
    }
    return '';
  }
}
