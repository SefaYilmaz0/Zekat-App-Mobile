class CalculationResult {
  final double totalAssets;
  final double totalDebts;
  final double netZakatableAmount;
  final double nisabThreshold;
  final bool isNisabReached;
  final double zakatToPay;
  final double wealthZakat;
  final double agricultureZakat;
  final double livestockZakat;
  final double goldRate;
  final double silverRate;
  final double conversionRate;

  CalculationResult({
    required this.totalAssets,
    required this.totalDebts,
    required this.netZakatableAmount,
    required this.nisabThreshold,
    required this.isNisabReached,
    required this.zakatToPay,
    this.wealthZakat = 0.0,
    this.agricultureZakat = 0.0,
    this.livestockZakat = 0.0,
    required this.goldRate,
    required this.silverRate,
    required this.conversionRate,
  });

  factory CalculationResult.empty() {
    return CalculationResult(
      totalAssets: 0,
      totalDebts: 0,
      netZakatableAmount: 0,
      nisabThreshold: 0,
      isNisabReached: false,
      zakatToPay: 0,
      wealthZakat: 0,
      agricultureZakat: 0,
      livestockZakat: 0,
      goldRate: 0,
      silverRate: 0,
      conversionRate: 1.0,
    );
  }
}
