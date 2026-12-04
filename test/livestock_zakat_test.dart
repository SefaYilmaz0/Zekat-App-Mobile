import 'package:flutter_test/flutter_test.dart';
import 'package:zekat_app_mobile/features/calculator/domain/livestock_zakat.dart';

void main() {
  const double unitPrice = 10000.0;

  group('calculateLivestockZakat', () {
    test('Sheep/Goat counts match fiqh thresholds', () {
      expect(calculateLivestockZakat(type: 'Koyun/Keçi', quantity: 39, unitPrice: unitPrice).value, equals(0.0));
      expect(calculateLivestockZakat(type: 'Koyun/Keçi', quantity: 40, unitPrice: unitPrice).value, equals(1 * unitPrice));
      expect(calculateLivestockZakat(type: 'Koyun/Keçi', quantity: 120, unitPrice: unitPrice).value, equals(1 * unitPrice));
      expect(calculateLivestockZakat(type: 'Koyun/Keçi', quantity: 121, unitPrice: unitPrice).value, equals(2 * unitPrice));
      expect(calculateLivestockZakat(type: 'Koyun/Keçi', quantity: 201, unitPrice: unitPrice).value, equals(3 * unitPrice));
      expect(calculateLivestockZakat(type: 'Koyun/Keçi', quantity: 400, unitPrice: unitPrice).value, equals(4 * unitPrice));
      expect(calculateLivestockZakat(type: 'Koyun/Keçi', quantity: 499, unitPrice: unitPrice).value, equals(4 * unitPrice));
      expect(calculateLivestockZakat(type: 'Sheep/Goat', quantity: 500, unitPrice: unitPrice).value, equals(5 * unitPrice));
    });

    test('Cattle counts match tebi/musinne combinations', () {
      expect(calculateLivestockZakat(type: 'Sığır/Manda', quantity: 29, unitPrice: unitPrice).value, equals(0.0));
      expect(calculateLivestockZakat(type: 'Sığır/Manda', quantity: 30, unitPrice: unitPrice).value, equals(1 * unitPrice));
      expect(calculateLivestockZakat(type: 'Sığır/Manda', quantity: 45, unitPrice: unitPrice).value, equals(1 * unitPrice));
      expect(calculateLivestockZakat(type: 'Sığır/Manda', quantity: 60, unitPrice: unitPrice).value, equals(2 * unitPrice));
      expect(calculateLivestockZakat(type: 'Sığır/Manda', quantity: 70, unitPrice: unitPrice).value, equals(2 * unitPrice));
      expect(calculateLivestockZakat(type: 'Sığır/Manda', quantity: 80, unitPrice: unitPrice).value, equals(2 * unitPrice));
      final res120 = calculateLivestockZakat(type: 'Cattle/Buffalo', quantity: 120, unitPrice: unitPrice);
      expect(res120.value, equals(3 * unitPrice));
      expect(res120.descriptionTr, equals('3 müsinne'));
    });

    test('Camel counts match fiqh tiers and >= 121 combinations', () {
      expect(calculateLivestockZakat(type: 'Deve', quantity: 4, unitPrice: unitPrice).value, equals(0.0));
      expect(calculateLivestockZakat(type: 'Deve', quantity: 5, unitPrice: unitPrice).value, equals(unitPrice / 10));
      expect(calculateLivestockZakat(type: 'Deve', quantity: 24, unitPrice: unitPrice).value, equals(4 * unitPrice / 10));
      expect(calculateLivestockZakat(type: 'Deve', quantity: 25, unitPrice: unitPrice).value, equals(1 * unitPrice));
      expect(calculateLivestockZakat(type: 'Deve', quantity: 50, unitPrice: unitPrice).value, equals(1 * unitPrice));
      expect(calculateLivestockZakat(type: 'Deve', quantity: 76, unitPrice: unitPrice).value, equals(2 * unitPrice));
      expect(calculateLivestockZakat(type: 'Deve', quantity: 91, unitPrice: unitPrice).value, equals(2 * unitPrice));
      expect(calculateLivestockZakat(type: 'Deve', quantity: 120, unitPrice: unitPrice).value, equals(2 * unitPrice));
      final res130 = calculateLivestockZakat(type: 'Camel', quantity: 130, unitPrice: unitPrice);
      expect(res130.value, equals(3 * unitPrice));
      expect(res130.descriptionTr, equals('2 bint lebun + 1 hıkka'));
      final res150 = calculateLivestockZakat(type: 'Camel', quantity: 150, unitPrice: unitPrice);
      expect(res150.value, equals(3 * unitPrice));
      expect(res150.descriptionTr, equals('3 hıkka'));
    });
  });
}
