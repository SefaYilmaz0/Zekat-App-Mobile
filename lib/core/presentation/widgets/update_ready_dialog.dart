import 'package:flutter/material.dart';

import '../../theme.dart';

/// Prompts the user with a prominent action button to finish installing
/// a downloaded Google Play flexible update.
class UpdateReadyDialog {
  const UpdateReadyDialog._();

  static Future<bool?> show(
    BuildContext context, {
    required bool isTr,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        final isDark = theme.brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.system_update_rounded,
                color: AppColors.primary,
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isTr ? 'Güncelleme Hazır' : 'Update Ready',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.bodyLarge?.color,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            isTr
                ? 'Yeni sürüm indirildi. Kurulumu tamamlamak için aşağıdaki "Şimdi Kur ve Başlat" butonuna dokunun.'
                : 'The new version has been downloaded. Tap "Install & Restart" below to finish updating.',
            style: const TextStyle(fontSize: 14, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                isTr ? 'Daha Sonra' : 'Later',
                style: TextStyle(
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                ),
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
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                isTr ? 'Şimdi Kur ve Başlat' : 'Install & Restart',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }
}
