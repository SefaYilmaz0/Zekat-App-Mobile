# ZekatApp Mobile — Uygulama Planı (Faz 2–6)

Bu doküman, yeni bir oturumun önceki konuşma geçmişine ihtiyaç duymadan planı doğrudan uygulayabilmesi için hazırlanmıştır.

---

## 0. Durum ve Bağlam (Yeni Oturum İçin)

- **Teknoloji Yığını:** Flutter, Riverpod (`flutter_riverpod`), Hive (`hive` / `hive_flutter`), `go_router`. Türkçe/İngilizce destekli; tüm veriler %100 yerel (cihazda) saklanır.
- **Mevcut Git Durumu:**
  - **Faz 1 tamamlandı** (`faz-1-dogruluk` dalı, commit `44cf2b3`). Henüz `master` dalına birleştirilmedi (merge edilmedi) ve uzak depoya pushlanmadı.
  - **Not:** Push yapıldığında CI otomatik olarak sürüm numarasını artırır (`version.json`).
  - **Yeni oturumun ilk adımı:** Kullanıcıya `faz-1-dogruluk` dalının `master`'a birleştirilip birleştirilmeyeceğini veya bu dal üzerinden devam edilip edilmeyeceğini sor.
  - **Öneri:** Her faz için bir öncekinden türeyen ayrı bir dal aç (`faz-2-kur`, `faz-3-odeme`, `faz-4-havl`, `faz-5-ux`, `faz-6-kapsam`).
- **Faz 1 Özeti (Tamamlanan İşler):**
  - Yeni dosyalar:
    - `lib/core/utils/number_parser.dart` (`parseLocalizedNumber`, `formatForInput`)
    - `lib/core/utils/sect_labels.dart` (`sectLabel`)
    - `lib/features/calculator/domain/livestock_zakat.dart` (`calculateLivestockZakat`)
  - `CalculationResult` sınıfına `wealthZakat`, `agricultureZakat`, `livestockZakat` alanları eklendi.
  - Gümüş nisabı **561 gr** yapıldı; borç düşümü **Şafii hariç** tüm mezheplere (`Hanefi`, `Maliki`, `Hanbeli`) uygulandı.
  - Tarım ürünlerinde (öşür) Hanefi dışı mezheplerde `details['quantityKg'] < 653` ise öşür muafiyeti uygulandı.
  - Kur servisinde ölü `FrankfurterService` kaldırıldı; yalnızca `GOLD`, `SILVER`, `USD`, `EUR` kurlarının tümü `> 0` ise önbelleğe yazılıyor. `goldRateProvider` ve `silverRateProvider` artık `exchangeRatesProvider` üzerinden türetiliyor.
  - Ayarlar ekranındaki kur yenileme butonu `ref.invalidate(exchangeRatesProvider)` çağırıyor.
- **Kesinleşmiş Fıkıh Kararları (Değiştirme):**
  - Altın nisabı: `80.18 gr` · Gümüş nisabı: `561 gr`
  - Borç düşümü: `Hanefi`, `Maliki`, `Hanbeli` mezheplerinde kısa vadeli borçlar düşülür; `Şafii` mezhebinde borç düşülmez.
  - Ziynet eşyası (takı): `Hanefi` mezhebinde zekata tabi; diğer mezheplerde muaf.
  - Öşür (tarım): Doğal sulamada `%10`, yapay sulamada `%5`; Hanefi dışı mezheplerde `653 kg` (5 vesk) nisabı aranır.
  - Hayvancılık (saime): `lib/features/calculator/domain/livestock_zakat.dart` içindeki klasik fıkıh tablosu geçerlidir.
- **Doğrulama Komutları:**
  - `flutter test`: Şu an **26 test** mevcut ve hepsi geçiyor; her faz sonunda tüm testler geçmeli.
  - `flutter analyze`: Proje yolundaki OneDrive ve Türkçe karakterler nedeniyle doğrudan bu klasörde analiz sunucusu çökebiliyor. Geçici çözüm: `lib`, `test`, `pubspec.yaml`, `pubspec.lock` ve `analysis_options.yaml` dosyalarını `$env:TEMP\zekat_analyze` altına kopyala, orada `flutter pub get; flutter analyze` çalıştır ("No issues found" olmalı), ardından geçici klasörü sil.
  - Hive model değişikliklerinden sonra kod üretimi zorunludur: `dart run build_runner build --delete-conflicting-outputs`
- **Kurallar:**
  - `.github`, `version.json`, Android imza dosyaları ve `keystore_base64.txt` dosyalarına dokunma.
  - Uzak depoya pushlama (`git push` yapma).
  - Her fazı bitirdikten sonra yerelde commit at ve bir sonraki faza geçmeden kullanıcıdan onay al.

---

## Faz 2 – Kur Şeffaflığı

**Hedef:** Kullanıcının hesaplamada kullanılan kurun kaynağını, güncelliğini ve çevrimdışı/tahmini olup olmadığını tek bakışta görmesi.

**Kapsam:**
- **Model (`lib/features/exchange_rates/domain/exchange_rate_model.dart`, `typeId: 8`, mevcut alanlar 0–4):**
  - `@HiveField(5, defaultValue: 'unknown') String source` ve `@HiveField(6, defaultValue: false) bool isFallback` alanlarını ekle.
  - İkisi de kurucu metotta varsayılan değerlerle isteğe bağlı olsun.
  - `build_runner` ile adaptörü yeniden üret.
- **Repository (`lib/features/exchange_rates/data/exchange_rate_repository.dart`):**
  - `TruncgilService` için `source: 'Truncgil'`, `GenelParaService` için `source: 'GenelPara'` ata.
  - Önbellek (`box.values`), kayıtlı değerlerini ve `lastUpdate` zamanını korusun.
  - Sabit kodlu taban değerler `isFallback: true, source: 'offline'` ile dönsün ve önbelleğe **yazılmasın**.
- **Özet Ekranı (`lib/features/summary/presentation/summary_screen.dart`):**
  - Hero kartının hemen altında `exchangeRatesProvider` verisinden türetilen tek satırlık kur bilgisi göster: `Kurlar HH:mm · {source}` (EN: `Rates HH:mm · {source}`).
  - Veri 24 saatten eskiyse turuncu renkte `⚠ Çevrimdışı – son kur X önce`, fallback kullanılıyorsa `⚠ Tahmini kur kullanılıyor` uyarısı göster.
  - Gövdeyi `RefreshIndicator` ile sar (`onRefresh: () async { ref.invalidate(exchangeRatesProvider); await ref.read(exchangeRatesProvider.future); }`); içteki kaydırılabilir alanda `AlwaysScrollableScrollPhysics` kullan.
- **Ayarlar Ekranı (`lib/features/settings/presentation/settings_screen.dart`):**
  - "Son Güncelleme" satırında gerçek `lastUpdate` (bugün değilse tarih + saat) ve kur kaynağını (`source`) göster.
- **Testler:**
  - `lib/core/utils/` altında saf bir tazelik yardımcı fonksiyonu (örn. `rateFreshnessLabel(DateTime lastUpdate, bool isFallback, DateTime now)`) yaz ve birim test ekle.

**Kabul Kriterleri:**
- Kullanıcı hangi kaynaktan ve ne zaman güncellenmiş kurlarla hesaplama yapıldığını ekranda görür.
- Çevrimdışı veya tahmini kur durumu açıkça işaretlenir.
- Özet ekranında aşağı çekip yenileme (pull-to-refresh) hesaplamayı günceller.

---

## Faz 3 – Ödeme Akışı

**Hedef:** Gerçek zekat ödeme alışkanlıklarına uygun, kısmi ödemeyi destekleyen ve aynı dönemin mükerrer kaydını önleyen akış.

**İlgili Dosyalar:** `lib/features/history/presentation/history_screen.dart`, `lib/features/history/presentation/widgets/zakat_payment_dialog.dart`, `lib/features/history/presentation/history_detail_screen.dart`, `lib/features/history/domain/history_model.dart` (`typeId: 6`, mevcut alanlar 0–15).

**Kapsam:**
- **Model (`history_model.dart`):**
  - `@HiveField(16) String? periodKey` alanını ekle. Her kayıt tek bir ödemeyi, `amount` alanı ise ödenen tutarı temsil eder.
  - `build_runner` ile adaptörü yeniden üret.
- **Dönem Anahtarı (`periodKey`):**
  - Havl tarihi tanımlıysa (`Hive.box('settings')` içindeki `zakat_hijri_month` ve `zakat_hijri_day` anahtarları): en son yıl dönümünün başladığı Hicri yıl, örn. `"havl-1447"`.
  - Havl tarihi tanımlı değilse: `"hijri-{mevcut Hicri yıl}"`.
  - Bu hesabı `lib/core/utils/` altında saf bir fonksiyona koy ve birim test yaz.
- **Mevcut Dönem Kartı (`history_screen.dart`):**
  - **Hesaplanan:** `calc.zakatToPay`
  - **Ödenen:** aynı `periodKey` değerine sahip kayıtların `amount` toplamı (farklı para birimindeki kayıtlar kurlar üzerinden dönüştürülür; diyalogdaki `_calculateAmountInAssetCurrency` mantığını incele).
  - **Kalan:** `max(0, Hesaplanan - Ödenen)`
  - **Durum etiketi:** `Ödenen == 0` ise `"Beklemede"`, `0 < Ödenen < Hesaplanan` ise `"Kısmen ödendi"`, `Kalan ≈ 0` ise `"Ödendi"`.
  - `Kalan <= 0.01` olduğunda buton devre dışı kalır ve `"Bu dönem ödendi"` yazar.
- **Buton Metni:** `"Ödendi olarak kaydet"` / `"Mark as paid"`.
- **Ödeme Diyaloğu (`zakat_payment_dialog.dart`):**
  - `addedDebt` ("Borç Olarak Ekle") seçeneğini ve kod yolunu kaldır; yalnızca `cashDeduction` ve `recordOnly` seçenekleri kalsın.
  - Bir tutar giriş alanı ekle: varsayılan değer kalan tutar (`formatForInput`), `parseLocalizedNumber` ile ayrıştırılır, geçerli aralık `0 < x <= kalan` (TR/EN hata mesajı ile).
  - `widget.zakatAmount` yerine kullanıcının girdiği tutarı düş ve kaydet; kayda `periodKey` ekle.
- **Eski Kayıtlar:**
  - `periodKey == null` olan eski kayıtlar mevcut dönem toplamına dahil edilmez.
  - `'added_debt'` yöntemli eski kayıtların rozeti geriye dönük uyumluluk için `history_detail_screen.dart` içinde gösterilmeye devam eder.

**Kabul Kriterleri:**
- Kısmi ödemeler kaydedilip kalan tutar doğru takip edilir.
- Ödemesi tamamlanmış dönem tekrar kaydedilemez.
- Dönem anahtarı ve ödeme toplamı birim testlerle doğrulanır.

---

## Faz 4 – Havl ve Hatırlatıcılar

**Hedef:** Yıllık zekat takibinin kullanıcı tarafından kolayca keşfedilmesi ve hatırlatıcıların her Hicri yılda kesintisiz çalışması.

**Kapsam:**
- **Özet Ekranı Kartı (`lib/features/summary/presentation/summary_screen.dart`):**
  - Yıl dönümü (havl) kartı (~L207 `ValueListenableBuilder`) her zaman görünür olmalı.
  - Tarih belirlenmemişse kart `"Zekat tarihinizi belirleyin"` çağrısı (CTA) gösterir ve dokunulduğunda tarih seçici diyaloğu açar.
  - Şu an `settings_screen.dart` (~L800–880, `"Zekat Yıl Dönümü"`) içinde bulunan tarih seçici diyaloğunu ortak bir bileşene (`lib/core/presentation/widgets/havl_date_dialog.dart`) taşı ve hem Özet hem Ayarlar ekranından kullan.
- **Hicri Gün Sınırlandırması (Clamp):**
  - `lib/core/utils/hijri_date_helper.dart` → `getNextZakatDate` içinde seçilen gün o Hicri ayın gün sayısını aşıyorsa (`HijriCalendar().getDaysInMonth(year, month)` veya `hijri` paketindeki eşdeğer metot ile), ayın son gününe sabitle. Buna birim test yaz.
- **Yıllık Hatırlatıcı Zinciri:**
  - `settings_screen.dart` (~L410–470) içinde bildirimlerin açık olup olmadığını tutan `Hive.box('settings')` anahtarını kontrol et.
  - `MainLayout.initState` (post-frame) veya `main` içinde: hatırlatıcılar açık ve havl tarihi tanımlıysa `NotificationService().scheduleZakatReminders(daysUntilAnniversary: HijriDateHelper.getDaysUntilNextZakat(...), isTr: ...)` çağır. Bu metot mevcut bildirimleri iptal edip yeniden planladığı için idempotenttir.

**Kabul Kriterleri:**
- Tarih seçmemiş kullanıcı da özet ekranında havl kartını görür ve tek dokunuşla tarih belirler.
- Uygulama açılışında bir sonraki yıl dönümü için bildirimler otomatik yenilenir.
- Hicri 30. gün seçimi 29 gün çeken aylarda hata vermez.

---

## Faz 5 – UX Sadeleştirme ve Erişilebilirlik

**Hedef:** Ekran kalabalığını azaltmak, hesaplanan rakamın dökümünü şeffaf göstermek ve okunabilirliği artırmak (`summary_screen.dart` ve ortak widget'lar).

**Kapsam:**
- **"Nasıl hesaplandı?" Dökümü:**
  - Sayfa altındaki uzun turuncu bilgi kartını kaldırıp yerine hero kartının altına açılır/kapanır bir `ExpansionTile`/kart ekle. Satırlar:
    - Zekata tabi varlıklar
    - Düşülen borçlar (Şafii için `"düşülmez"`)
    - Muaf ziynet (Hanefi dışı)
    - Net matrah, nisab eşiği, `%2,5` servet zekatı (`calc.wealthZakat`)
    - Öşür (`calc.agricultureZakat`), hayvan zekatı (`calc.livestockZakat`)
    - Toplam zekat
    - Ayrıca `sectLabel` kullanan mevcut mezhep açıklama cümlesi.
- **Gereksiz Elemanların Kaldırılması:**
  - `"Varlıklarım"` başlığının yanındaki `"Yeni Ekle"` `TextButton`'ını ve hero kartındaki `"NİSAB MİKTARI ÜSTÜNDE/ALTINDA"` rozetini kaldır. Ortadaki büyük FAB ve boş durum ekleme butonu kalsın.
- **Etiket Düzeltmesi:**
  - `"Mevcut Net Varlık"` etiketini `"Zekata tabi net tutar"` / `"Net zakatable amount"` olarak değiştir.
- **Okunabilirlik ve Kontrast:**
  - `9/10/11 pt` yazı boyutlarını en az `12 pt` yap; açık temada `Colors.grey.shade400/500` metinlerini `shade600` veya daha koyu bir tona çek. Kapsam: Özet, Geçmiş, Ayarlar, form kontrolleri (`AppPillGroup` alt yazısı 9 pt), `main_layout` alt menü etiketleri ve varlık satırları.
- **Tema Renkleri:**
  - Dosyalara dağıtılmış `Color(0xFFF3A712)` yerine `AppColors` sabiti veya `Theme.of(context).primaryColor` kullan. Karanlık temada `LinearProgressIndicator` arka planını `Colors.white12` yap.
- **Binlik Ayırıcılı Giriş Biçimlendirici:**
  - `lib/core/utils/number_parser.dart` içine tam sayı kısmını yerel ayırıcıyla (TR `"."` / EN `","`) gruplayan ve ondalık kısma dokunmayan `ThousandsSeparatorInputFormatter` ekle. 5 varlık formunda kullan ve `parseLocalizedNumber` ile gidiş-dönüş (round-trip) testi yaz.
- **Hata Ekranı:**
  - Ham `Text('Hata: $error')` yerine ikon, anlaşılır bir mesaj ve `exchangeRatesProvider`'ı geçersiz kılan `"Tekrar dene"` butonu göster.

**Kabul Kriterleri:**
- Özet ekranı sadeleşir, kullanıcı çıkan zekatın hesabını adım adım görebilir ve 12 pt altında yazı kalmaz.

---

## Faz 6 – Kapsam ve Güven

**Hedef:** Ticari mal ve yatırım kapsamını tamamlamak, yerel yedekleme ile veri kaybını önlemek ve rehberde kaynak şeffaflığı sağlamak.

**Kapsam:**
- **Ticari Mal & Yatırım Kategorisi:**
  - `lib/features/assets/domain/asset_model.dart` içindeki `AssetCategory` enumuna `@HiveField(7) trade` ekle ve `build_runner` çalıştır.
  - Tüm `switch (AssetCategory)` yapılarını bul (`grep -rn "AssetCategory\." lib`) ve güncelle: en azından `currency_constants.dart` (`calculateDynamicAssetValueTRY` içinde `details['originalAmount']` / döviz kuru ile hesaplama, nakit gibi), `history_detail_screen.dart` (ikon/renk/alt başlık), `app_asset_tile.dart`, `pdf_report_service.dart`, `add_asset_dialog.dart` (kategori listesi + form yönlendirmesi).
  - Form: `CashAssetForm` bileşenini yeniden kullan (varlık adı alanı + para birimi + tutar); başlık `"Ticari Mal & Yatırım"`, alt başlık `"Stok, hisse, fon, kripto, altın hesabı"`.
  - Hesaplama: `trade` kategorisi mevcut `else` dalı üzerinden otomatik olarak `%2,5` havuzuna girer.
  - Test: Ticari varlık + nisap üstü → `%2,5` zekat testi ekle.
- **JSON Yedekleme (Dışa / İçe Aktarma):**
  - Ayarlar ekranına `"Verileri Dışa Aktar"` ve `"Verileri İçe Aktar"` seçenekleri ekle.
  - Dışa aktarma: `assets`, `history`, `appState` ve `settings` anahtarlarını (havl, hatırlatıcılar) JSON (`version: 1`) olarak serileştir, `path_provider` ile geçici dosyaya yaz ve `share_plus` ile paylaş.
  - İçe aktarma: Dosya seçme yöntemi için karar gerekir — **yeni paket (`file_picker`) eklemeden önce kullanıcıya sor** (alternatif: JSON metnini bir metin alanına yapıştırma). İçe aktarma öncesinde mevcut verilerin üzerine yazılacağını bildiren onay diyaloğu göster.
- **Rehber Kaynakları:**
  - `lib/features/guide/presentation/guide_screen.dart` içindeki her karta `"Kaynaklar"` bölümü ekle.
  - **Önemli:** Kaynakları veya URL'leri kesinlikle uydurma; kullanıcıdan Diyanet referanslarını (sayfa/madde bağlantıları) iste. Kullanıcı sağlayana kadar yer tutucu bırak veya `settings_screen.dart` (~L663) içindeki `"Diyanet Fıkıh Standartları ile Uyumlu"` ibaresini kaldır.
  - Rehberdeki `"Tarım Ürünleri: 650 kg"` ifadesini `"653 kg (5 vesk; Hanefi'de nisap aranmaz)"` olarak düzelt.
- **Proje Temizliği:**
  - Kök dizindeki `analyze_output.txt` ve `analyze_output2.txt` dosyalarını sil.
  - `pubspec.yaml` içindeki `description` alanını `"Zekat hesaplama ve takip uygulaması"` olarak güncelle.

**Kabul Kriterleri:**
- Esnaf ve yatırımcılar varlıklarını uygun kategoriden girip %2,5 hesaplatabilir.
- Kullanıcı tüm verilerini dışa/içe aktararak yedekleyebilir.
- Rehberdeki tüm fıkıh kuralları doğrulanmış kaynaklara dayanır.

---

## İlerleme Durumu

| Faz | Başlık | Durum |
|---|---|---|
| Faz 1 | Doğruluk ve Fıkıh Düzeltmeleri | ✅ Tamamlandı (`faz-1-dogruluk`, `44cf2b3`) |
| Faz 2 | Kur Şeffaflığı | ✅ Tamamlandı (`faz-2-kur`) |
| Faz 3 | Ödeme Akışı | ✅ Tamamlandı (`faz-3-odeme`) |
| Faz 4 | Havl ve Hatırlatıcılar | ✅ Tamamlandı (`faz-4-havl`) |
| Faz 5 | UX Sadeleştirme ve Erişilebilirlik | ✅ Tamamlandı (`faz-5-ux`) |
| Faz 6 | Kapsam ve Güven | ✅ Tamamlandı (`faz-6-kapsam`) |
