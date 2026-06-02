# Hedef Sayı — Flutter Mobil Oyunu

Parmağını sürükleyerek sayı ve işlemleri birleştir, hedef sayıya ulaş!

## Kurulum

### Gereksinimler
- Flutter SDK 3.0+  →  https://flutter.dev/docs/get-started/install
- Android Studio veya Xcode (iOS için)

### Adımlar

```bash
# 1. Projeyi aç
cd sayi_oyunu

# 2. Bağımlılıkları yükle
flutter pub get

# 3. Emülatör veya gerçek cihazda çalıştır
flutter run

# 4. Release APK (Android)
flutter build apk --release

# 5. Release IPA (iOS — Mac gerekli)
flutter build ios --release
```

## Proje Yapısı

```
lib/
├── main.dart          → Uygulama girişi, tema
├── models.dart        → GameToken, GameResult veri modelleri
├── game_logic.dart    → Token üretimi, soldan sağa hesaplama
├── game_painter.dart  → CustomPainter: daireler, trail çizgisi
├── game_screen.dart   → Ana ekran, gesture yönetimi
└── result_sheet.dart  → Sonuç bottom sheet
```

## Oynanış

1. Herhangi bir **sayı dairesine** parmağını koy
2. Elini **kaldırmadan** işlem ve sayı dairelerinin üzerinden geçir
3. **= dairesine** gelince sonuç otomatik gösterilir
4. Hesaplama **soldan sağa**, kullanıcı sırasına göre yapılır (işlem önceliği yok)

## Özellikler

- 5 benzersiz tek basamaklı sayı + 1 adet 25/50/75
- 3–4 adet işlem sembolü (sınırsız kullanım)
- Canlı hesaplama: geçtikçe sonuç güncellenir
- Tam isabet / 10 fark içinde / uzak puan sistemi
- HapticFeedback (dokunuş titreşimi)
- Pulse animasyonu (tam isabette hedef sayı büyür)
- Ziyaret sırası badge (her dairede küçük numara)
