# XeraFarm

[English](README.en.md) | Bahasa Indonesia

Aplikasi manajemen peternakan ayam petelur berbasis Flutter untuk Android dan iOS. XeraFarm membantu mencatat populasi kandang, produksi telur harian, kesehatan ternak, stok gudang, penjualan, hutang piutang, karyawan, dan laporan dalam satu aplikasi.

## Screenshot Tampilan Menu dan Fungsi

Screenshot asli dari aplikasi (render UI Flutter) dengan data contoh peternakan.

| Beranda dan Menu Utama | Menu Operasional |
| --- | --- |
| <img src="docs/screenshots/beranda-menu-utama.svg" alt="Beranda XeraFarm dengan ringkasan populasi, produksi, HDP, penjualan, dan menu utama" width="260"> | <img src="docs/screenshots/menu-operasional.svg" alt="Menu Operasional XeraFarm: kandang, produksi harian, kesehatan, penjualan, jadwal, harga telur, dan hutang piutang" width="260"> |

| Menu Gudang | Menu Laporan |
| --- | --- |
| <img src="docs/screenshots/menu-gudang.svg" alt="Menu Gudang XeraFarm" width="260"> | <img src="docs/screenshots/menu-laporan.svg" alt="Menu Laporan XeraFarm" width="260"> |

## Fungsi Utama

- **Beranda**: ringkasan populasi ayam, produksi terakhir, HDP, FCR, dan penjualan hari ini.
- **Kandang**: data kandang dan populasi ternak.
- **Produksi harian**: pencatatan telur, pakan, HDP, dan FCR.
- **Kesehatan**: vaksin, obat, vitamin, dan pemeriksaan.
- **Jadwal**: pengingat vaksin dan pemberian obat.
- **Gudang**: stok pakan dan kebutuhan operasional.
- **Penjualan (POS)**: transaksi telur dan produk lain, termasuk pemindaian barcode.
- **Harga telur**: pencatatan harga telur harian.
- **Hutang piutang**: pemantauan piutang dan hutang usaha.
- **Karyawan**: data karyawan, absensi, dan tugas.
- **Jurnal dan laporan**: ringkasan keuangan dan operasional peternakan.
- **Akun**: profil peternakan, anggota, perangkat, dan pengaturan aplikasi.

## Teknologi

- Flutter dan Dart
- Android dan iOS
- GitHub Actions untuk build iOS unsigned
- Supabase disiapkan sebagai backend, belum live untuk pengguna umum

## Menjalankan Proyek

```bash
flutter pub get
flutter run
```

Build Android:

```bash
flutter build apk --release
```

Build iOS membutuhkan macOS dan Xcode. Workflow GitHub Actions pada repo ini membangun IPA unsigned untuk pengujian sideload, bukan untuk App Store atau TestFlight.

## Lisensi

Lisensi bisnis/komersial dengan kewajiban lapor dan atribusi hak cipta. Lihat [LICENSE](LICENSE). Setiap penggunaan, penyalinan, modifikasi, distribusi, atau penerapan komersial wajib dilaporkan dan disetujui tertulis oleh pemegang hak cipta, dengan atribusi hak cipta tetap dicantumkan.
