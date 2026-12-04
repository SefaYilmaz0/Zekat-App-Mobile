import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../domain/enums.dart';
import '../../services/notification_service.dart';
import '../../theme.dart';
import '../../utils/hijri_date_helper.dart';

class HavlDateDialog {
  static Future<bool?> show({
    required BuildContext context,
    required Box settingsBox,
    required Language language,
    int? currentMonth,
    int? currentDay,
  }) {
    final isTr = language == Language.tr;
    int selectedMonth = (currentMonth ?? 9).clamp(1, 12);
    int selectedDay = (currentDay ?? 1).clamp(1, 30);

    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setStateDialog) {
            return AlertDialog(
              backgroundColor: Theme.of(dialogContext).colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                isTr ? 'Zekat Yıl Dönümü' : 'Zakat Anniversary',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isTr
                        ? 'Zekatınızı her yıl ödediğiniz Hicri tarihi seçin. (Örn: 15 Ramazan)'
                        : 'Select the Hijri date you pay your Zakat every year. (e.g. 15 Ramadan)',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        flex: 1,
                        child: DropdownButton<int>(
                          value: selectedDay,
                          isExpanded: true,
                          items: List.generate(30, (i) => i + 1)
                              .map(
                                (d) => DropdownMenuItem(
                                  value: d,
                                  child: Text('$d'),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setStateDialog(() => selectedDay = val);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: DropdownButton<int>(
                          value: selectedMonth,
                          isExpanded: true,
                          items: List.generate(12, (i) => i + 1)
                              .map(
                                (m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(
                                    HijriDateHelper.getHijriMonthName(
                                      m,
                                      language,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setStateDialog(() => selectedMonth = val);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  if (currentMonth != null && currentDay != null) ...[
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed: () async {
                        await settingsBox.delete('zakat_hijri_month');
                        await settingsBox.delete('zakat_hijri_day');
                        await NotificationService().cancelAllReminders();
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      },
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.red,
                        size: 18,
                      ),
                      label: Text(
                        isTr ? 'Tarihi Temizle' : 'Clear Date',
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text(
                    isTr ? 'İptal' : 'Cancel',
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () async {
                    await settingsBox.put('zakat_hijri_month', selectedMonth);
                    await settingsBox.put('zakat_hijri_day', selectedDay);
                    final notifEnabled =
                        settingsBox.get(
                              'notifications_enabled',
                              defaultValue: false,
                            )
                            as bool;
                    if (notifEnabled) {
                      final days =
                          HijriDateHelper.getDaysUntilNextZakat(
                            selectedMonth,
                            selectedDay,
                          ) ??
                          0;
                      await NotificationService().scheduleZakatReminders(
                        daysUntilAnniversary: days,
                        isTr: isTr,
                      );
                    }
                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext, true);
                    }
                  },
                  child: Text(isTr ? 'Kaydet' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
