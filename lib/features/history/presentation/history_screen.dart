import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../core/domain/enums.dart';
import '../../../core/providers/app_state_provider.dart';
import '../domain/history_model.dart';
import '../../calculator/presentation/calculator_provider.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/hijri_date_helper.dart';
import '../../../core/utils/zakat_period.dart';
import '../../../core/theme.dart';
import 'package:intl/intl.dart';
import '../../exchange_rates/presentation/exchange_rate_provider.dart';
import 'history_detail_screen.dart';
import 'widgets/zakat_payment_dialog.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  String _getCurrencySymbol(String currencyCode) {
    switch (currencyCode.toUpperCase()) {
      case 'USD':
        return '\$';
      case 'EUR':
        return '€';
      case 'TRY':
      default:
        return '₺';
    }
  }

  Widget _buildStatusBadge(PeriodPaymentStatus status, bool isTr, bool isDark) {
    final String label;
    final Color bgColor;
    final Color textColor;

    switch (status) {
      case PeriodPaymentStatus.pending:
        label = isTr ? 'Beklemede' : 'Pending';
        bgColor = isDark ? Colors.white10 : Colors.grey.shade200;
        textColor = isDark ? Colors.grey.shade300 : Colors.grey.shade700;
        break;
      case PeriodPaymentStatus.partiallyPaid:
        label = isTr ? 'Kısmen ödendi' : 'Partially paid';
        bgColor = AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.14);
        textColor = isDark ? AppColors.primary : AppColors.primaryDark;
        break;
      case PeriodPaymentStatus.paid:
        label = isTr ? 'Ödendi' : 'Paid';
        bgColor = AppColors.green.withValues(alpha: isDark ? 0.2 : 0.14);
        textColor = AppColors.green;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(color: textColor, fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildAmountRow(
    String label,
    String value,
    BuildContext context, {
    bool isBold = false,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: isBold
                ? Theme.of(context).textTheme.bodyLarge?.color
                : Colors.grey.shade600,
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor ?? Theme.of(context).textTheme.bodyLarge?.color,
            fontSize: isBold ? 16 : 14,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final isTr = appState.language == Language.tr;
    final calcAsync = ref.watch(calculatorProvider);
    final currentZakat = calcAsync.value?.zakatToPay ?? 0.0;
    final rates = ref.watch(exchangeRatesProvider).value ?? [];
    final sym = appState.currency.symbol;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: Text(isTr ? 'Geçmiş' : 'History', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 24, color: Theme.of(context).textTheme.displayLarge?.color)),
        centerTitle: true,
      ),
      body: ValueListenableBuilder<Box>(
        valueListenable: Hive.box('settings').listenable(keys: ['zakat_hijri_month', 'zakat_hijri_day']),
        builder: (context, settingsBox, _) {
          final hawlMonth = settingsBox.get('zakat_hijri_month') as int?;
          final hawlDay = settingsBox.get('zakat_hijri_day') as int?;
          final now = DateTime.now();
          final periodKey = computePeriodKey(
            now: now,
            hawlMonth: hawlMonth,
            hawlDay: hawlDay,
          );

          return ValueListenableBuilder<Box<HistoryModel>>(
            valueListenable: Hive.box<HistoryModel>('history').listenable(),
            builder: (context, historyBox, _) {
              final summary = summarizePeriodPayment(
                periodKey: periodKey,
                calculatedZakat: currentZakat,
                historyItems: historyBox.values,
                targetCurrency: appState.currency,
                exchangeRates: rates,
              );
              final items = historyBox.values.toList().reversed.toList();

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      isTr ? 'Zekat hesaplama ve ödeme geçmişiniz' : 'Your zakat calculation and payment history',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                      textAlign: TextAlign.center,
                    ),
                  ),

                  // Mevcut Dönem Card
                  Text(isTr ? 'MEVCUT DÖNEM' : 'CURRENT PERIOD', style: TextStyle(color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: appState.isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: appState.isDark ? Colors.white10 : Colors.transparent),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(isTr ? 'Dönem Zekatı' : 'Period Zakat', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Theme.of(context).textTheme.bodyLarge?.color)),
                                  Text('${DateFormat('MMMM yyyy', isTr ? 'tr_TR' : 'en_US').format(now)} / ${HijriDateHelper.formatHijriMonthYear(now, appState.language)}', style: TextStyle(color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontSize: 12)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildStatusBadge(summary.status, isTr, appState.isDark),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildAmountRow(
                          isTr ? 'Hesaplanan' : 'Calculated',
                          '$sym${formatCurrency(summary.calculated, appState.language)}',
                          context,
                        ),
                        const SizedBox(height: 8),
                        _buildAmountRow(
                          isTr ? 'Ödenen' : 'Paid',
                          '$sym${formatCurrency(summary.paid, appState.language)}',
                          context,
                          valueColor: summary.paid > 0 ? AppColors.green : null,
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        _buildAmountRow(
                          isTr ? 'Kalan' : 'Remaining',
                          '$sym${formatCurrency(summary.remaining, appState.language)}',
                          context,
                          isBold: true,
                          valueColor: summary.isFullyPaid
                              ? AppColors.green
                              : Theme.of(context).primaryColor,
                        ),
                        if (summary.calculated > 0 && summary.paid > 0) ...[
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: (summary.paid / summary.calculated).clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: appState.isDark ? Colors.white12 : Colors.grey.shade200,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              summary.isFullyPaid ? AppColors.green : AppColors.primary,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ],
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: (calcAsync.value == null || !summary.canRecordPayment)
                                ? null
                                : () async {
                                    final currentRates = ref.read(exchangeRatesProvider).value ?? [];
                                    final success = await ZakatPaymentDialog.show(
                                      context: context,
                                      remainingAmount: summary.remaining,
                                      periodKey: summary.periodKey,
                                      calculationResult: calcAsync.value!,
                                      appState: appState,
                                      exchangeRates: currentRates,
                                    );

                                    if (success == true && context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(isTr ? 'Zekat ödemesi başarıyla kaydedildi!' : 'Zakat payment saved successfully!'),
                                          backgroundColor: const Color(0xFF10B981),
                                        ),
                                      );
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(context).primaryColor,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: appState.isDark ? Colors.grey.shade800 : Colors.grey.shade300,
                              disabledForegroundColor: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              elevation: 0,
                            ),
                            child: Text(
                              summary.isFullyPaid
                                  ? (isTr ? 'Bu dönem ödendi' : 'This period is paid')
                                  : (isTr ? 'Ödendi olarak kaydet' : 'Mark as paid'),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Arşiv Section
                  Text(isTr ? 'ARŞİV' : 'ARCHIVE', style: TextStyle(color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                  const SizedBox(height: 8),

                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          isTr ? 'Henüz geçmiş ödeme kaydı bulunmuyor.' : 'No history records found.',
                          style: TextStyle(color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                        ),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => HistoryDetailScreen(historyItem: item),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: appState.isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: appState.isDark ? Colors.white10 : Colors.transparent),
                                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary.withValues(alpha: 0.1),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(item.period, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Theme.of(context).textTheme.bodyLarge?.color)),
                                                  Text(
                                                    item.hijriDate != null
                                                        ? '${item.gregorian} / ${item.hijriDate}'
                                                        : item.gregorian,
                                                    style: TextStyle(color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontSize: 12),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Row(
                                        children: [
                                          Text('${_getCurrencySymbol(item.currency)}${formatCurrency(item.amount, appState.language)}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Theme.of(context).primaryColor)),
                                          const SizedBox(width: 4),
                                          Icon(Icons.chevron_right_rounded, color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600, size: 22),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('${item.assetCount} ${isTr ? "Varlık Kalemi" : "Asset Items"}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                                      Text(DateFormat('dd/MM/yyyy').format(DateTime.parse(item.date)), style: TextStyle(color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontSize: 12)),
                                    ],
                                  )
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

