import '../domain/enums.dart';

/// Mezhebin kullanıcıya gösterilecek yerelleştirilmiş adını döner.
String sectLabel(Sect sect, Language language) {
  final isTr = language == Language.tr;
  switch (sect) {
    case Sect.hanefi:
      return isTr ? 'Hanefi' : 'Hanafi';
    case Sect.safi:
      return isTr ? 'Şafii' : "Shafi'i";
    case Sect.maliki:
      return isTr ? 'Maliki' : 'Maliki';
    case Sect.hanbeli:
      return isTr ? 'Hanbeli' : 'Hanbali';
  }
}
