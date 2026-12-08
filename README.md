# Atölye Günlük 2.0

Teknik ekiplerin açık arızalarını, tamamlanan ve bekleyen işlerini ve kişisel notlarını takip ettiği,
**internet gerektirmeyen** Android uygulaması (Flutter + SQLite).

## Özellikler

- **Ana ekran:** dört renkli kart — Açık Arızalar (kırmızı), Tamamlanan İşler (yeşil), Bekleyen İşler
  (altın), Kişisel Notlar (mavi). Her kartta adet, "+" / "Kayıt ekle" ve kendi kayıt listesi vardır.
  "Yeni kayıt" düğmesi kategori sorar. Üstte Arşiv, Çöp Kutusu ve Diğer; altında "WhatsApp paylaş".
- **Açık arıza:** ekipman (zorunlu, en az 3 karakter, örn. `FLU13`), açıklama, konum, tarih (varsayılan
  bugün), **Crest Var / Crest Yok** (zorunlu), isteğe bağlı fotoğraf. Düzenleme mevcut kaydı günceller
  (kimlik korunur).
- **Bekleyen iş:** açıklama zorunlu; düzenlenir, silinir, tamamlanır.
- **Tamamlama:** tarih ve saat otomatik kaydedilir. Tamamlanan İşler listesinde yalnızca **bugün**
  tamamlananlar görünür; önceki günlerinkiler otomatik arşive taşınır (silinmez).
- **Kişisel not:** açıklama zorunlu; kameradan veya galeriden fotoğraf (uygulama klasörüne kopyalanır),
  küçük önizleme, tam ekran yakınlaştırılabilir görünüm, fotoğrafı kaldırma.
- **Uzun basma menüsü:** Düzenle · Yukarı taşı · Aşağı taşı · Tamamlandı olarak işaretle (yalnızca açık
  arıza ve bekleyen iş) · Sil. Sıralama yalnızca kategori içinde çalışır ve veritabanında saklanır.
- **Çöp Kutusu:** silme yumuşaktır. Tür ve oluşturulma tarihi görünür; "Geri yükle" kaydı eski
  kategorisine döndürür; "Kalıcı sil" onay ister.
- **Arşiv:** günlere göre gruplu; her gün için tamamlanan adedi ve kayıt özetleri.
- **JPG raporu:** tek, içeriğe göre uzayan JPG. Açık Arızalar / Tamamlanan / Bekleyen bölümleri renkli,
  ikonlu ve adetli. Arıza satırında ekipman solda; konum · tarih · Crest aynı satırda sağda küçük punto
  (Crest Var yeşil, Crest Yok kırmızı; uzun konum kısaltılır). Kişisel notlar ve arşiv rapora girmez.
- **Hatırlatma:** hafta içi 16:00 (Europe/Istanbul) "Atölye Raporunu Doldur". **OK** kapatır,
  **Ertele** 5/10/15/20/30 dakika seçtirir. Uygulama her açıldığında planlama denetlenir.

## GitHub'a yükleme ve APK üretme

1. Bu ZIP'in içeriğini depoya **olduğu gibi** yükleyin (`.github` klasörü dahil; nokta ile başlayan
   klasörler gizli görünebilir). Eski sürümün üzerine yüklüyorsanız aynı adlı dosyalar değiştirilir;
   2.0'da boşaltılan `lib/screens/faults_screen.dart`, `jobs_screens.dart`, `notes_screen.dart`,
   `lib/report/paginator.dart` ve `test/paginator_test.dart` dosyalarını silebilirsiniz.
2. Varsayılan dal `main` veya `master` olmalı. Yükleme derlemeyi başlatır; elle başlatmak için
   **Actions → Build Release APK → Run workflow**.
3. Bitince **Artifacts → AtolyeGunluk-release-apk** içindeki `app-release.apk` dosyasını indirip kurun.
   Aynı uygulamanın üzerine kurulursa veritabanı **güvenli geçişle** (v1 → v2) yükseltilir, kayıtlar korunur.

APK debug anahtarıyla imzalanır; **eski sürümü farklı anahtarla kurduysanız** önce kaldırmanız gerekir
(bu da veriyi siler). Aynı derleme ortamından üretilen sürümler üst üste kurulabilir.

## Yerelde çalıştırma

```bash
flutter pub get
flutter test
flutter build apk --release
```

Gereken sürümler: Flutter 3.50.x (Dart 3.13+), JDK 21, Android `compileSdk 37`
(flutter_local_notifications 23 gerektirir).

## Proje yapısı

```
lib/core/            tarih ve doğrulama
lib/models/          Record, CrestStatus, arşiv modelleri
lib/data/            SQLite şeması + migration, RecordsRepository, SnapshotStore, PhotoStore
lib/notifications/   hatırlatma planı (saf Dart), servis, flutter_local_notifications bağdaştırıcısı
lib/report/          rapor verisi, ölçek, çizim, JPG kodlama, paylaşım
lib/screens/         ana ekran, bölüm, form, detay, çöp kutusu, arşiv, hatırlatma ayarları
lib/widgets/         ortak bileşenler
test/                veri katmanı, migration, hatırlatma, rapor ölçeği/kodlayıcı testleri
```

## Veritabanı (sürüm 2)

`records` alanları: `id, kind+status (fault/pending/completed/note), title, description, location,
crest_status, created_at, completed_at, archived, deleted_at (deleted), photo_path, sort_order`
(+ `record_date`, `completed_date`, `updated_at`). Sütun eklerken `AppDatabase.version` artırılır,
`upgrade` içinde `PRAGMA table_info` ile kontrol edilen, veri silmeyen adım eklenir.
