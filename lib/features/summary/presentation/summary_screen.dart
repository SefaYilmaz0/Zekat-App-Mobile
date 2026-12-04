import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../core/domain/enums.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/hijri_date_helper.dart';
import '../../../core/utils/rate_freshness.dart';
import '../../../core/utils/sect_labels.dart';
import 'package:share_plus/share_plus.dart';
import '../../calculator/presentation/calculator_provider.dart';
import '../../assets/domain/asset_model.dart';
import '../../assets/presentation/widgets/add_asset_dialog.dart';
import '../services/pdf_report_service.dart';
import 'widgets/pdf_preview_screen.dart';
import '../../../core/theme.dart';
import '../../../core/constants/currency_constants.dart';
import '../../exchange_rates/presentation/exchange_rate_provider.dart';
import '../../../core/presentation/widgets/app_card.dart';
import '../../../core/presentation/widgets/app_asset_tile.dart';
import '../../../core/presentation/widgets/havl_date_dialog.dart';

class GridPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (double i = -size.height; i < size.width; i += 20) {
      canvas.drawLine(Offset(i, 0), Offset(i + size.height, size.height), paint);
      canvas.drawLine(Offset(i + size.height, 0), Offset(i, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SummaryScreen extends ConsumerStatefulWidget {
  const SummaryScreen({super.key});

  @override
  ConsumerState<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends ConsumerState<SummaryScreen> {
  void _deleteAsset(BuildContext context, AssetModel asset, bool isTr) {
    final box = Hive.box<AssetModel>('assets');
    box.delete(asset.id);
    
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isTr ? '${asset.name} silindi' : '${asset.name} deleted'),
        action: SnackBarAction(
          label: isTr ? 'Geri Al' : 'Undo',
          onPressed: () {
            box.put(asset.id, asset);
          },
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildBreakdownRow(
    BuildContext context,
    String label,
    String value, {
    bool isBold = false,
    Color? valueColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: isBold
                    ? Theme.of(context).textTheme.bodyLarge?.color
                    : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 14 : 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: valueColor ?? Theme.of(context).textTheme.bodyLarge?.color,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final isTr = appState.language == Language.tr;
    final calcAsync = ref.watch(calculatorProvider);
    final calc = calcAsync.value;
    final assetsAsync = ref.watch(assetsProvider);
    final ratesAsync = ref.watch(exchangeRatesProvider);
    final rates = ratesAsync.value ?? [];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: Text(isTr ? 'Özet' : 'Summary', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 24, color: Theme.of(context).textTheme.displayLarge?.color)),
        centerTitle: true,
        actions: [
          if (calc != null) ...[
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_rounded),
              color: AppColors.primary,
              onPressed: () async {
                final assets = assetsAsync.value ?? [];
                final pdfBytes = await PdfReportService.generateReport(
                  calc: calc,
                  assets: assets,
                  appState: appState,
                  isTr: isTr,
                );
                if (context.mounted) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PdfPreviewScreen(pdfBytes: pdfBytes),
                    ),
                  );
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.share_rounded),
              color: AppColors.primary,
              onPressed: () {
                final sym = appState.currency.symbol;
                final text = isTr
                    ? 'ZekatApp ile hesaplanan Toplam Zekat Tutarı: $sym${formatCurrency(calc.zakatToPay, appState.language)}\nNisab Sınırı: $sym${formatCurrency(calc.nisabThreshold, appState.language, decimalDigits: 0)}\nZekata tabi net tutar: $sym${formatCurrency(calc.netZakatableAmount, appState.language, decimalDigits: 0)}'
                    : 'Total Zakat calculated with ZakatApp: $sym${formatCurrency(calc.zakatToPay, appState.language)}\nNisab Limit: $sym${formatCurrency(calc.nisabThreshold, appState.language, decimalDigits: 0)}\nNet zakatable amount: $sym${formatCurrency(calc.netZakatableAmount, appState.language, decimalDigits: 0)}';
                SharePlus.instance.share(ShareParams(text: text));
              },
            ),
          ],
        ],
      ),
      body: calcAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, size: 40, color: AppColors.debtRed),
                const SizedBox(height: 12),
                Text(
                  isTr ? 'Hesaplama yüklenemedi' : 'Could not load calculation',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).textTheme.bodyLarge?.color,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  isTr
                      ? 'Güncel kurlar alınırken bir sorun oluştu. Lütfen tekrar deneyin.'
                      : 'There was a problem loading exchange rates. Please try again.',
                  style: TextStyle(
                    fontSize: 13,
                    color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(exchangeRatesProvider),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    isTr ? 'Tekrar dene' : 'Try again',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
        data: (calc) {
          final progressPercent = calc.nisabThreshold > 0 
            ? (calc.netZakatableAmount / calc.nisabThreshold).clamp(0.0, 1.0) 
            : 0.0;
            
          final assets = assetsAsync.value ?? [];
          final myAssets = assets.where((a) => a.category != AssetCategory.debt).toList();
          final myDebts = assets.where((a) => a.category == AssetCategory.debt).toList();
          final primaryRate = primaryRateFrom(rates);
          final rateNow = DateTime.now();
          final rateStatus = primaryRate != null
              ? evaluateRateFreshness(
                  lastUpdate: primaryRate.lastUpdate,
                  isFallback: primaryRate.isFallback,
                  now: rateNow,
                )
              : null;
          final rateLabel = primaryRate != null
              ? rateFreshnessLabel(
                  primaryRate.lastUpdate,
                  primaryRate.isFallback,
                  rateNow,
                  source: primaryRate.source,
                  language: appState.language,
                )
              : null;
          final isRateWarning =
              rateStatus == RateFreshnessStatus.stale ||
              rateStatus == RateFreshnessStatus.fallback;

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async {
              ref.invalidate(exchangeRatesProvider);
              await ref.read(exchangeRatesProvider.future);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 80),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Hero Card (Dark Slate Grey)
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2E3643),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        )
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(painter: GridPatternPainter()),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
                            child: Column(
                              children: [
                                Text(
                                  isTr ? 'TOPLAM ÖDENECEK ZEKAT' : 'TOTAL ZAKAT',
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                                ),
                                const SizedBox(height: 8),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${appState.currency.symbol}${formatCurrency(calc.zakatToPay, appState.language)}',
                                    style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.bold, letterSpacing: -1),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  HijriDateHelper.formatHijri(DateTime.now(), appState.language),
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (rateLabel != null) ...[
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (!isRateWarning) ...[
                            Icon(
                              Icons.schedule_rounded,
                              size: 14,
                              color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              rateLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isRateWarning ? FontWeight.w600 : FontWeight.w500,
                                color: isRateWarning
                                    ? (appState.isDark ? Colors.orange.shade300 : Colors.orange.shade800)
                                    : (appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ] else
                    const SizedBox(height: 24),

                // "How was it calculated?" Breakdown Card
                AppCard(
                  margin: const EdgeInsets.only(bottom: 24),
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      leading: const Icon(Icons.calculate_outlined, color: AppColors.primary, size: 22),
                      title: Text(
                        isTr ? 'Nasıl hesaplandı?' : 'How was it calculated?',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                      ),
                      children: [
                        _buildBreakdownRow(
                          context,
                          isTr ? 'Zekata tabi varlıklar' : 'Zakatable assets',
                          '${appState.currency.symbol}${formatCurrency(calc.zakatableAssets, appState.language)}',
                        ),
                        _buildBreakdownRow(
                          context,
                          isTr ? 'Düşülen borçlar' : 'Deducted debts',
                          appState.sect == Sect.safi
                              ? (isTr ? 'düşülmez' : 'not deducted')
                              : (calc.deductedDebts > 0
                                  ? '- ${appState.currency.symbol}${formatCurrency(calc.deductedDebts, appState.language)}'
                                  : '${appState.currency.symbol}${formatCurrency(0, appState.language)}'),
                          valueColor: appState.sect != Sect.safi && calc.deductedDebts > 0
                              ? AppColors.debtRed
                              : null,
                        ),
                        if (appState.sect != Sect.hanefi)
                          _buildBreakdownRow(
                            context,
                            isTr ? 'Muaf ziynet' : 'Exempt jewelry',
                            '${appState.currency.symbol}${formatCurrency(calc.exemptJewelry, appState.language)}',
                          ),
                        const Divider(height: 16),
                        _buildBreakdownRow(
                          context,
                          isTr ? 'Net matrah' : 'Net zakatable amount',
                          '${appState.currency.symbol}${formatCurrency(calc.netZakatableAmount, appState.language)}',
                          isBold: true,
                        ),
                        _buildBreakdownRow(
                          context,
                          isTr ? 'Nisab eşiği' : 'Nisab threshold',
                          '${appState.currency.symbol}${formatCurrency(calc.nisabThreshold, appState.language, decimalDigits: 0)}',
                        ),
                        _buildBreakdownRow(
                          context,
                          isTr ? '%2,5 servet zekatı' : '2.5% wealth zakat',
                          '${appState.currency.symbol}${formatCurrency(calc.wealthZakat, appState.language)}',
                        ),
                        _buildBreakdownRow(
                          context,
                          isTr ? 'Öşür' : 'Ushr',
                          '${appState.currency.symbol}${formatCurrency(calc.agricultureZakat, appState.language)}',
                        ),
                        _buildBreakdownRow(
                          context,
                          isTr ? 'Hayvan zekatı' : 'Livestock zakat',
                          '${appState.currency.symbol}${formatCurrency(calc.livestockZakat, appState.language)}',
                        ),
                        const Divider(height: 16),
                        _buildBreakdownRow(
                          context,
                          isTr ? 'Toplam zekat' : 'Total zakat',
                          '${appState.currency.symbol}${formatCurrency(calc.zakatToPay, appState.language)}',
                          isBold: true,
                          valueColor: AppColors.primary,
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: appState.isDark ? 0.12 : 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            isTr
                                ? (appState.sect != Sect.safi
                                    ? "Zekat hesaplaması, ${sectLabel(appState.sect, appState.language)} mezhebine uygun olarak mevcut varlıklarınızdan vadesi gelmiş borçlarınız düşüldükten sonra kalan net matrahın %2.5'i (1/40) üzerinden yapılmıştır."
                                    : "Zekat hesaplaması, ${sectLabel(appState.sect, appState.language)} mezhebine uygun olarak elde mevcut zekata tabi varlıklar üzerinden doğrudan (borçlar düşülmeksizin) %2.5 (1/40) olarak yapılmıştır.")
                                : (appState.sect != Sect.safi
                                    ? "Zakat calculation is based on 2.5% (1/40) of your net wealth after deducting due debts, according to the ${sectLabel(appState.sect, appState.language)} school."
                                    : "Zakat calculation is based on 2.5% (1/40) directly on eligible assets without deducting debts, according to the ${sectLabel(appState.sect, appState.language)} school."),
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.45,
                              color: appState.isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Zakat Anniversary Countdown Card
                ValueListenableBuilder<Box>(
                  valueListenable: Hive.box('settings').listenable(keys: ['zakat_hijri_month', 'zakat_hijri_day']),
                  builder: (context, box, child) {
                    final hMonth = box.get('zakat_hijri_month') as int?;
                    final hDay = box.get('zakat_hijri_day') as int?;

                    if (hMonth == null || hDay == null) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 24),
                        decoration: BoxDecoration(
                          color: appState.isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: appState.isDark ? 0.35 : 0.25),
                          ),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => HavlDateDialog.show(
                              context: context,
                              settingsBox: box,
                              language: appState.language,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.calendar_month_rounded, color: AppColors.primary, size: 22),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isTr ? 'Zekat tarihinizi belirleyin' : 'Set your zakat date',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: Theme.of(context).textTheme.bodyLarge?.color,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          isTr ? 'Hicri yıl dönümünüzü (havl) takip edin' : 'Track your Hijri zakat anniversary (hawl)',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    final daysLeft = HijriDateHelper.getDaysUntilNextZakat(hMonth, hDay) ?? 0;
                    const totalDays = 354; // Hicri yıl ortalama
                    final progress = (1 - (daysLeft / totalDays)).clamp(0.0, 1.0);
                    final monthName = HijriDateHelper.getHijriMonthName(hMonth, appState.language);
                    final isUrgent = daysLeft <= 30;
                    final timeLeftText = daysLeft == 0
                        ? (isTr ? 'Bugün' : 'Today')
                        : (isTr ? '$daysLeft Gün' : '$daysLeft Days');

                    return Container(
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: appState.isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isUrgent ? Colors.red.withValues(alpha: 0.3) : (appState.isDark ? Colors.white10 : Colors.transparent)),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => HavlDateDialog.show(
                            context: context,
                            settingsBox: box,
                            language: appState.language,
                            currentMonth: hMonth,
                            currentDay: hDay,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.event_available_rounded, color: isUrgent ? Colors.red : AppColors.primary, size: 18),
                                        const SizedBox(width: 8),
                                        Text(isTr ? 'Zekat Yıl Dönümü' : 'Zakat Anniversary', style: TextStyle(color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontSize: 12, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                    Text('$hDay $monthName', style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).textTheme.bodyLarge?.color)),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(isTr ? 'Kalan Süre:' : 'Time Left:', style: TextStyle(fontSize: 12, color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600)),
                                    Text(timeLeftText, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: isUrgent ? Colors.red : Theme.of(context).textTheme.bodyLarge?.color)),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 6,
                                  backgroundColor: appState.isDark ? Colors.white12 : Colors.grey.shade200,
                                  valueColor: AlwaysStoppedAnimation<Color>(isUrgent ? Colors.red : AppColors.primary),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                // Nisab Progress Card (White)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: appState.isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: appState.isDark ? Colors.white10 : Colors.transparent),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isTr ? 'Zekata tabi net tutar' : 'Net zakatable amount',
                            style: TextStyle(
                              color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                '${appState.currency.symbol}${formatCurrency(calc.netZakatableAmount, appState.language, decimalDigits: 0)}',
                                style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).textTheme.bodyLarge?.color),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: progressPercent,
                        minHeight: 10,
                        backgroundColor: appState.isDark ? Colors.white12 : Colors.grey.shade200,
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '0',
                            style: TextStyle(
                              color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(isTr ? 'Nisab Sınırı' : 'Nisab Limit', style: const TextStyle(color: AppColors.primary, fontSize: 12)),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    '${appState.currency.symbol}${formatCurrency(calc.nisabThreshold, appState.language, decimalDigits: 0)}',
                                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          )
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Breakdown section title
                Text(
                  isTr ? 'Varlıklarım' : 'My Assets',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).textTheme.displayLarge?.color,
                  ),
                ),
                const SizedBox(height: 16),

                // Assets List Card
                AppCard(
                  child: myAssets.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Column(
                            children: [
                              Container(
                                width: 64, height: 64,
                                decoration: BoxDecoration(
                                  color: appState.isDark ? Colors.white10 : Colors.grey.shade100,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.post_add_rounded,
                                  color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                isTr ? 'Henüz varlık eklenmedi.' : 'No assets added yet.',
                                style: TextStyle(
                                  color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => AddAssetDialog.show(context),
                                child: Text(isTr ? 'Varlık Ekle' : 'Add Asset', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                              )
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: myAssets.length,
                        separatorBuilder: (context, index) => Divider(
                          height: 1,
                          color: appState.isDark ? AppColors.borderDark : AppColors.borderLight,
                        ),
                        itemBuilder: (context, index) {
                          final asset = myAssets[index];
                          final dynamicValue = CurrencyConstants.calculateDynamicAssetValueTRY(
                            asset: asset,
                            goldRate: calc.goldRate * calc.conversionRate,
                            silverRate: calc.silverRate * calc.conversionRate,
                            exchangeRates: rates,
                          ) / calc.conversionRate;

                          return AppAssetTile(
                            asset: asset,
                            dynamicValue: dynamicValue,
                            isDebt: false,
                            language: appState.language,
                            currencySymbol: appState.currency.symbol,
                            sect: appState.sect,
                            onEdit: () => AddAssetDialog.show(context, existingAsset: asset),
                            onDelete: () => _deleteAsset(context, asset, isTr),
                          );
                        },
                      ),
                ),
                const SizedBox(height: 24),

                // Debts Card
                AppCard(
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: appState.isDark ? AppColors.debtRedBgDark : AppColors.debtRedBgLight,
                          borderRadius: myDebts.isEmpty 
                            ? BorderRadius.circular(18)
                            : const BorderRadius.vertical(top: Radius.circular(18)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.money_off_rounded, color: AppColors.debtRed, size: 20),
                                const SizedBox(width: 8),
                                Text(isTr ? 'Toplam Borçlar' : 'Total Debts', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Theme.of(context).textTheme.bodyLarge?.color)),
                              ],
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  '- ${appState.currency.symbol}${formatCurrency(calc.totalDebts, appState.language)}',
                                  style: const TextStyle(color: AppColors.debtRed, fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (myDebts.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 20, bottom: 24),
                          child: Text(
                            isTr ? 'Borç kaydı bulunmuyor.' : 'No debts found.',
                            style: TextStyle(
                              color: appState.isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: myDebts.length,
                          separatorBuilder: (context, index) => Divider(
                            height: 1,
                            color: appState.isDark ? AppColors.borderDark : Colors.red.shade50,
                          ),
                          itemBuilder: (context, index) {
                            final asset = myDebts[index];
                            final dynamicValue = CurrencyConstants.calculateDynamicAssetValueTRY(
                              asset: asset,
                              goldRate: calc.goldRate * calc.conversionRate,
                              silverRate: calc.silverRate * calc.conversionRate,
                              exchangeRates: rates,
                            ) / calc.conversionRate;

                            return AppAssetTile(
                              asset: asset,
                              dynamicValue: dynamicValue,
                              isDebt: true,
                              language: appState.language,
                              currencySymbol: appState.currency.symbol,
                              sect: appState.sect,
                              onEdit: () => AddAssetDialog.show(context, existingAsset: asset),
                              onDelete: () => _deleteAsset(context, asset, isTr),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
            ),
          );
        },
      ),
    );
  }
}

