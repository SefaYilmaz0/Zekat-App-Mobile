class LivestockZakatResult {
  final double value;
  final String descriptionTr;
  final String descriptionEn;

  const LivestockZakatResult({
    required this.value,
    required this.descriptionTr,
    required this.descriptionEn,
  });

  static const empty = LivestockZakatResult(
    value: 0.0,
    descriptionTr: '',
    descriptionEn: '',
  );
}

/// Saime (otlatılan) hayvanlar için klasik fıkıh tablosuna göre zekat hesaplar.
///
/// Sığır (≥ 60) için tebi (2 yaş) ve müsinne (3 yaş) arasındaki yaş/değer farkı
/// girilen birim fiyat üzerinden yaklaşık kabul edilir.
LivestockZakatResult calculateLivestockZakat({
  required String type,
  required int quantity,
  required double unitPrice,
}) {
  if (quantity <= 0 || unitPrice < 0) {
    return LivestockZakatResult.empty;
  }

  if (type.contains('Koyun') || type.contains('Sheep')) {
    int count = 0;
    if (quantity >= 40 && quantity <= 120) {
      count = 1;
    } else if (quantity >= 121 && quantity <= 200) {
      count = 2;
    } else if (quantity >= 201 && quantity <= 399) {
      count = 3;
    } else if (quantity >= 400) {
      count = quantity ~/ 100;
    }

    if (count == 0) return LivestockZakatResult.empty;
    return LivestockZakatResult(
      value: count * unitPrice,
      descriptionTr: '$count koyun/keçi',
      descriptionEn: '$count sheep/goat',
    );
  }

  if (type.contains('Sığır') || type.contains('Cattle')) {
    if (quantity < 30) return LivestockZakatResult.empty;

    int tebi = 0;
    int musinne = 0;

    if (quantity < 40) {
      tebi = 1;
    } else if (quantity < 60) {
      musinne = 1;
    } else {
      int bestRemainder = quantity + 1;
      for (int m = quantity ~/ 40; m >= 0; m--) {
        final remAfterM = quantity - (40 * m);
        final t = remAfterM ~/ 30;
        final rem = remAfterM - (30 * t);
        if (rem < bestRemainder || (rem == bestRemainder && m > musinne)) {
          bestRemainder = rem;
          musinne = m;
          tebi = t;
        }
      }
    }

    final partsTr = <String>[
      if (tebi > 0) '$tebi tebi',
      if (musinne > 0) '$musinne müsinne',
    ];
    final partsEn = <String>[
      if (tebi > 0) "$tebi tabi'",
      if (musinne > 0) '$musinne musinnah',
    ];

    // Not: Tebi ve müsinne yaş farkı girilen birim fiyat üzerinden yaklaşık alınır.
    return LivestockZakatResult(
      value: (tebi + musinne) * unitPrice,
      descriptionTr: partsTr.join(' + '),
      descriptionEn: partsEn.join(' + '),
    );
  }

  if (type.contains('Deve') || type.contains('Camel')) {
    if (quantity < 5) return LivestockZakatResult.empty;

    if (quantity < 25) {
      final sheep = quantity ~/ 5;
      return LivestockZakatResult(
        value: sheep * (unitPrice / 10),
        descriptionTr: '$sheep koyun',
        descriptionEn: '$sheep sheep',
      );
    }

    if (quantity <= 35) {
      return LivestockZakatResult(
        value: unitPrice,
        descriptionTr: '1 bint mahad',
        descriptionEn: '1 bint makhad',
      );
    }
    if (quantity <= 45) {
      return LivestockZakatResult(
        value: unitPrice,
        descriptionTr: '1 bint lebun',
        descriptionEn: '1 bint labun',
      );
    }
    if (quantity <= 60) {
      return LivestockZakatResult(
        value: unitPrice,
        descriptionTr: '1 hıkka',
        descriptionEn: '1 hiqqah',
      );
    }
    if (quantity <= 75) {
      return LivestockZakatResult(
        value: unitPrice,
        descriptionTr: "1 ceza'a",
        descriptionEn: "1 jadha'ah",
      );
    }
    if (quantity <= 90) {
      return LivestockZakatResult(
        value: 2 * unitPrice,
        descriptionTr: '2 bint lebun',
        descriptionEn: '2 bint labun',
      );
    }
    if (quantity <= 120) {
      return LivestockZakatResult(
        value: 2 * unitPrice,
        descriptionTr: '2 hıkka',
        descriptionEn: '2 hiqqah',
      );
    }

    // 121 ve üzeri: her 40 devede 1 bint lebun, her 50 devede 1 hıkka
    int bestBintLebun = 0;
    int bestHikka = 0;
    int bestRemainder = quantity + 1;
    for (int h = quantity ~/ 50; h >= 0; h--) {
      final remAfterH = quantity - (50 * h);
      final b = remAfterH ~/ 40;
      final rem = remAfterH - (40 * b);
      if (rem < bestRemainder || (rem == bestRemainder && h > bestHikka)) {
        bestRemainder = rem;
        bestHikka = h;
        bestBintLebun = b;
      }
    }

    final partsTr = <String>[
      if (bestBintLebun > 0) '$bestBintLebun bint lebun',
      if (bestHikka > 0) '$bestHikka hıkka',
    ];
    final partsEn = <String>[
      if (bestBintLebun > 0) '$bestBintLebun bint labun',
      if (bestHikka > 0) '$bestHikka hiqqah',
    ];

    return LivestockZakatResult(
      value: (bestBintLebun + bestHikka) * unitPrice,
      descriptionTr: partsTr.join(' + '),
      descriptionEn: partsEn.join(' + '),
    );
  }

  return LivestockZakatResult.empty;
}
