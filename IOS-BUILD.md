# XeraFarm iOS: status dan cara build

Dicek 30 Des 2026 dari Linux (VM Muse).

## Yang sudah siap di project

- Folder `ios/` lengkap: Runner.xcodeproj, bundle id `id.irfan.xerafarm`,
  deployment target iOS 15.0, Swift 5.0, signing Automatic.
- Ikon lengkap semua ukuran, ikon marketing 1024x1024 tanpa alpha.
- Info.plist sudah punya izin kamera, galeri, lokasi, Bluetooth (Indonesia).
- Plugin semua mendukung iOS: camera_avfoundation, geolocator_apple,
  image_picker_ios, package_info_plus, shared_preferences_foundation
  (terdaftar di GeneratedPluginRegistrant.m). Minimum plugin iOS 13,
  di bawah target 15.0, aman.
- Fitur khusus Android (printer Bluetooth/USB, notifikasi lokal, file)
  sudah dijaga MissingPluginException di lib/main.dart, jadi di iOS
  menampilkan pesan tidak didukung, bukan crash. Printer Bluetooth klasik
  di iPhone memang wajib bersertifikat MFi, USB OTG tidak didukung.
- `dart analyze lib`: bersih, 14 info gaya saja.
- Versi ikut pubspec: 1.3.9+23.

## Blocker jujur: tidak bisa build IPA dari Linux

Dibuktikan langsung: `flutter build` di Linux hanya punya subcommand
aar, apk, appbundle, bundle, linux, web. Tidak ada ios/ipa, karena
toolchain iOS (Xcode, SDK iOS, codesign) hanya ada di macOS, aturan Apple.
Tidak ada jalan resmi maupun tidak resmi yang waras dari VM Linux ini
untuk menghasilkan IPA yang bisa dipasang.

## Tiga jalan yang benar-benar bisa

1. **GitHub Actions (gratis, tanpa Mac, tanpa akun berbayar)**
   Workflow `.github/workflows/build.yml` job `ios` jalan di macos-latest,
   menghasilkan `xerafarm-unsigned.ipa` sebagai artifact.
   Syarat: project ini harus di-push ke repo GitHub (sekarang belum repo git).
   IPA unsigned hanya bisa dipasang lewat sideload AltStore/SideStore
   dengan Apple ID gratis, berlaku 7 hari lalu harus refresh.
   Cocok buat coba di iPhone sendiri, bukan buat pengguna lain.

2. **Codemagic + TestFlight/App Store (resmi)**
   `codemagic.yaml` sudah ada: workflow ios-workflow, bundle id sama,
   build IPA App Store. Syarat: akun Apple Developer berbayar
   (US$99/tahun), integrasi App Store Connect di Codemagic bernama
   `codemagic`, dan app id.irfan.xerafarm dibuat di App Store Connect.
   Ini satu-satunya jalan supaya orang lain bisa install normal.

3. **Mac fisik / sewa Mac cloud**
   `flutter build ipa --release --export-options-plist=ios/ExportOptions.plist`
   setelah teamID di file itu diisi. Untuk coba lokal tanpa akun berbayar:
   buka ios/Runner.xcworkspace di Xcode, pilih Personal Team Apple ID
   gratis, Run ke iPhone kabel, berlaku 7 hari.

## Catatan sebelum rilis resmi

- Isi teamID di ios/ExportOptions.plist.
- Siapkan privacy policy URL dan label privasi App Store Connect
  (kamera, lokasi, foto dipakai; data lokal di perangkat).
- Uji di iPhone asli: barcode kamera, denah lokasi, galeri foto profil.
  Belum pernah ada bukti jalan di iOS, baru persiapan project.
- Test lama: 40 lolos, 18 gagal (golden/screenshot) sebelum perubahan ini,
  bukan kegagalan khusus iOS.
