import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n_part0.dart';
import 'i18n_part1.dart';
import 'i18n_part2.dart';
import 'i18n_part3.dart';

const kGreen = Color(0xFF1D6B3C);
const kGreenDark = Color(0xFF144E2B);
const kNavy = Color(0xFF0F2846);
const kLogoGreen = Color(0xFF20B37C);
const kYellow = Color(0xFFE8A020);
const kBg = Color(0xFFF4F7F2);
const kInk = Color(0xFF1B2A20);
const kMuted = Color(0xFF64756A);
const kRed = Color(0xFFC0392B);

void main() => runApp(const XeraFarmApp());

// ---------- helpers ----------
String newId() => DateTime.now().microsecondsSinceEpoch.toString();
double dv(Object? v) => v is num
    ? v.toDouble()
    : double.tryParse('${v ?? ''}'.replaceAll(',', '.')) ?? 0;
int iv(Object? v) => dv(v).round();
String isoOf(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String todayIso() => isoOf(DateTime.now());
String daysAgo(int n) => isoOf(DateTime.now().subtract(Duration(days: n)));

const _bulan = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];
const _hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const _monthsEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _daysEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _monthsShortEn = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _daysShortEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
String dateId(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  if (d == null) return iso ?? '-';
  final m = _lang == 'en' ? _monthsEn[d.month - 1] : _bulan[d.month - 1];
  return '${d.day} $m ${d.year}';
}

String dateLongId(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  if (d == null) return iso ?? '-';
  final h = _lang == 'en' ? _daysEn[d.weekday - 1] : _hari[d.weekday - 1];
  final m = _lang == 'en' ? _monthsEn[d.month - 1] : _bulan[d.month - 1];
  return '$h, ${d.day} $m ${d.year}';
}

const _bulanSingkat = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const _hariSingkat = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
String dateShortId(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  if (d == null) return iso ?? '-';
  final h = _lang == 'en'
      ? _daysShortEn[d.weekday - 1]
      : _hariSingkat[d.weekday - 1];
  final m = _lang == 'en'
      ? _monthsShortEn[d.month - 1]
      : _bulanSingkat[d.month - 1];
  return '$h, ${d.day} $m ${d.year}';
}

String shiftIso(String iso, int days) =>
    isoOf((DateTime.tryParse(iso) ?? DateTime.now()).add(Duration(days: days)));

String todayLong() {
  final d = DateTime.now();
  final h = _lang == 'en' ? _daysEn[d.weekday - 1] : _hari[d.weekday - 1];
  final m = _lang == 'en' ? _monthsEn[d.month - 1] : _bulan[d.month - 1];
  return '$h, ${d.day} $m ${d.year}';
}

String groupNum(num v) {
  final neg = v < 0;
  final s = v.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '${neg ? '-' : ''}$b';
}

String rp(num v) => 'Rp${groupNum(v)}';
String dec(num v, [int p = 1]) => _lang == 'en'
    ? v.toStringAsFixed(p)
    : v.toStringAsFixed(p).replaceAll('.', ',');

void snack(BuildContext c, String msg) {
  ScaffoldMessenger.of(c).showSnackBar(
    SnackBar(content: XText(msg), behavior: SnackBarBehavior.floating),
  );
}

// ---------- v1.3.0: peran, izin, bahasa ----------
const kRoles = ['pemilik', 'admin', 'kasir', 'kandang'];
const kRoleLabels = {
  'pemilik': 'Pemilik',
  'admin': 'Admin',
  'kasir': 'Kasir',
  'kandang': 'Karyawan Kandang',
};
String roleLabel(String? r) => kRoleLabels[r] ?? 'Pemilik';
int roleRank(String? r) => switch (r) {
  'pemilik' => 3,
  'admin' => 2,
  'kasir' => 1,
  'kandang' => 1,
  _ => 3,
};

/// Izin menu per peran. Tampilan sama, menu terlarang disembunyikan.
bool roleCan(String? role, String menu) {
  final r = kRoles.contains(role) ? role! : 'pemilik';
  if (r == 'pemilik') return true;
  if (r == 'admin') {
    return !const {'hapusAkun', 'kelolaPemilik'}.contains(menu);
  }
  if (r == 'kasir') {
    return const {
      'beranda',
      'pos',
      'gudang',
      'akun',
      'printer',
      'qris',
      'barcode',
      'pengaturan',
      'notifikasi',
    }.contains(menu);
  }
  // karyawan kandang
  return const {
    'beranda',
    'kandang',
    'produksi',
    'kesehatan',
    'jadwal',
    'gudang',
    'karyawan',
    'afkir',
    'denah',
    'peringatan',
    'akun',
    'pengaturan',
    'notifikasi',
    'mutasi',
  }.contains(menu);
}

bool roleCanEdit(String? role, String menu) {
  if (!roleCan(role, menu)) return false;
  final r = kRoles.contains(role) ? role! : 'pemilik';
  if (menu == 'gudang' && (r == 'kasir' || r == 'kandang')) return false;
  if (menu == 'qris' && r == 'kasir') return false; // kasir tampilkan saja
  return true;
}

String _lang = 'id';
String tr(String id, String en) => _lang == 'en' ? en : id;

/// Kamus fragmen untuk teks berinterpolasi (jumlah, tanggal, nama di tengah
/// kalimat). Kunci dicocokkan sebagai frasa utuh, terpanjang dulu.
const _kEnFragments = <String, String>{
  'akan dihapus permanen dari perangkat ini':
      'will be permanently deleted from this device',
  'belum ada di produk POS. Tambahkan sebagai produk baru?':
      'is not in POS products yet. Add it as a new product?',
  'catatan lain (lihat ekspor Excel)': 'more records (see Excel export)',
  'catatan terakhir (sebelumnya': 'latest records (previously',
  'ekor mati pada': 'birds died in the',
  'Pisahkan ayam sakit dan periksa gejala':
      'Isolate sick birds and check symptoms',
  'jenis barang': 'item types',
  'pengingat dalam 7 hari': 'reminders in 7 days',
  'pengingat dijadwalkan di HP ini': 'reminders scheduled on this phone',
  'perangkat USB ditemukan': 'USB devices found',
  'perangkat ditemukan': 'devices found',
  'peringatan belum dibaca': 'unread alerts',
  'wajib diisi': 'is required',
  'hanya bisa melihat denah': 'can only view the map',
  'Jalankan migration perangkat utama di Supabase':
      'Run the primary-device migration in Supabase',
  'Versi aplikasi': 'App version',
  'pada hari ini': 'today',
  'pengingat disiapkan': 'reminders prepared',
  'target ayam petelur sekitar': 'layer target around',
  'Jatuh tempo': 'Due date',
  'jatuh tempo': 'due date',
  'Hari ini': 'Today',
  'hari ini': 'today',
  'Belum ada catatan jurnal pada': 'No journal records on',
  'Belum ada transaksi penjualan pada': 'No sales transactions on',
  'Catatan produksi': 'Production record',
  'Barang yang menipis': 'Low-stock items',
  'Segera pesan ulang agar operasional tidak terganggu, terutama pakan dan kemasan telur': 'Reorder soon so operations are not disrupted, especially feed and egg packaging',
  'Berikut jawaban lokal': 'Here is the local answer',
  'API AI merespons': 'AI API responded',
  'Gagal menghubungi API AI': 'Failed to contact the AI API',
  'Gagal cek status': 'Failed to check status',
  'Gagal membaca berkas': 'Failed to read file',
  'Gagal membuat berkas': 'Failed to create file',
  'Gagal memuat perangkat': 'Failed to load devices',
  'Gagal mendaftarkan perangkat': 'Failed to register device',
  'Gagal mengambil data': 'Failed to fetch data',
  'Gagal mengambil foto': 'Failed to take photo',
  'Gagal mengambil gambar': 'Failed to get image',
  'Gagal mengeluarkan perangkat': 'Failed to remove device',
  'Gagal mengirim data': 'Failed to send data',
  'Tidak bisa menghubungi server': 'Cannot contact the server',
  'Server menjawab': 'Server responded',
  'Status server': 'Server status',
  'Terakhir sinkron': 'Last synced',
  'Tautan tersalin': 'Link copied',
  'Tautan WhatsApp tersalin': 'WhatsApp link copied',
  'Tautan checkout tersalin': 'Checkout link copied',
  'WhatsApp tidak bisa dibuka': 'WhatsApp could not be opened',
  'Kamera tidak bisa dipakai untuk memindai':
      'Camera cannot be used for scanning',
  'Menu ini tidak tersedia untuk peran': 'This menu is not available for the',
  'Minta Pemilik atau Admin bila Anda butuh akses':
      'Ask the Owner or Admin if you need access',
  'Undangan diterima. Peran Anda sekarang':
      'Invitation accepted. Your role is now',
  'Peran diubah menjadi': 'Role changed to',
  'Kode berlaku sampai': 'Code valid until',
  'Kode undangan': 'Invitation code',
  'Halo, Anda diundang bergabung ke': 'Hello, you are invited to join',
  'di XeraFarm sebagai': 'on XeraFarm as',
  'Cara pakai': 'How to use',
  'buka XeraFarm, pilih Daftar, isi nama, email':
      'open XeraFarm, choose Register, enter your name, email',
  'kata sandi, lalu masukkan kode undangan di atas':
      'password, then enter the invitation code above',
  'Pakai kode referral XeraFarm saya': 'Use my XeraFarm referral code',
  'Masuk server sebagai': 'Signed in to server as',
  'Masuk server': 'Server sign-in',
  'Bluetooth terhubung': 'Bluetooth connected',
  'USB terhubung': 'USB connected',
  'Printer gagal': 'Printer failed',
  'Produk ditemukan': 'Product found',
  'Tampilkan QRIS': 'Show QRIS',
  'Lihat semua': 'See all',
  'Tandai semua dibaca': 'Mark all as read',
  'Input koordinat': 'Enter coordinates',
  'Kunci lokasi': 'Lock location',
  'Buka kunci lokasi': 'Unlock location',
  'ditandai di lokasi Anda': 'marked at your location',
  'Terakhir aktif': 'Last active',
  'Tanda utama tersimpan di HP ini': 'Primary mark saved on this phone',
  'server belum terjangkau': 'server unreachable',
  'Di server belum': 'Not on server yet',
  'Izin notifikasi belum diberikan': 'Notification permission not granted yet',
  'Jadwal kesehatan terdekat': 'Nearest health schedule',
  'Jadwal berikutnya': 'Next schedule',
  'Harga telur terbaru': 'Latest egg price',
  'Hutang belum lunas': 'Outstanding debt',
  'Piutang belum lunas': 'Outstanding receivables',
  'Populasi saat ini': 'Current population',
  'Rata-rata pemakaian': 'Average usage',
  'Total nilai sisa stok': 'Total remaining stock value',
  'Total penjualan': 'Total sales',
  'Jumlah transaksi': 'Number of transactions',
  'Transaksi tersimpan': 'Transaction saved',
  'Saldo jurnal': 'Journal balance',
  'Arus kas neto': 'Net cash flow',
  'Laba rugi': 'Profit and loss',
  'TOTAL PEMASUKAN': 'TOTAL INCOME',
  'TOTAL PENGELUARAN': 'TOTAL EXPENSES',
  'Pemasukan': 'Income',
  'Pengeluaran': 'Expenses',
  'saldo awal': 'opening balance',
  'saldo akhir': 'closing balance',
  'nilai sisa': 'remaining value',
  'Nilai masuk': 'Incoming value',
  'nilai keluar': 'outgoing value',
  'dibayar': 'paid',
  'Pembeli': 'Buyer',
  'gaji': 'salary',
  'bulan': 'month',
  'minggu': 'weeks',
  'hari': 'days',
  'ekor': 'birds',
  'butir': 'eggs',
  'catatan': 'records',
  'menipis': 'low',
  'poin': 'points',
  'terisi': 'filled',
  'rata-rata sebelumnya': 'previous average',
  'Periksa pakan, air, cahaya, dan kesehatan ayam':
      'Check feed, water, lighting, and bird health',
  'Program dasar layer': 'Basic layer program',
  'booster tiap': 'booster every',
  'sesuai daerah': 'as per region',
  'obat cacing tiap': 'deworming every',
  'vitamin saat cuaca ekstrem atau setelah vaksin':
      'vitamins during extreme weather or after vaccination',
  'Ayam sakit pisahkan segera dan catat gejalanya':
      'Isolate sick birds immediately and record their symptoms',
  'Data peternakan pengguna': 'User farm data',
  'populasi': 'population',
  'Saya asisten lokal XeraFarm. Data Anda saat ini':
      'I am the local XeraFarm assistant. Your current data',
  'Mode AI online aktif': 'Online AI mode active',
  'Pratinjau': 'Preview',
  'Riwayat': 'History',
  'Selisih': 'Difference',
  'Terakhir': 'Last',
  'Terbaru': 'Latest',
  'Sisa': 'Remaining',
  'sisa': 'remaining',
  'Umur': 'Age',
  'keluar': 'out',
  'masuk': 'in',
  'pada': 'on',
  'sebagai': 'as',
  'dengan': 'with',
  'untuk': 'for',
  'dari': 'from',
  'atau': 'or',
  'dan': 'and',
  'di': 'at',
  'ke': 'to',
};

final Map<String, String> _kEnAll = {
  ...kEn0,
  ...kEn1,
  ...kEn2,
  ...kEn3,
  ..._kEnFragments,
};
List<String>? _kEnKeysSorted;

/// Terjemahkan teks UI ke Inggris bila bahasa EN aktif. Teks persis dari
/// kamus dulu, lalu frasa terpanjang untuk teks berinterpolasi. Data yang
/// disimpan tidak diubah, hanya tampilan.
String tx(String s) {
  if (_lang != 'en' || s.isEmpty) return s;
  final exact = _kEnAll[s];
  if (exact != null) return exact;
  var out = s;
  final keys = _kEnKeysSorted ??= (_kEnAll.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length)));
  for (final k in keys) {
    if (k.length < 3 || !out.contains(k)) continue;
    out = out.replaceAllMapped(
      RegExp('(?<![A-Za-z])${RegExp.escape(k)}(?![A-Za-z])'),
      (_) => _kEnAll[k]!,
    );
  }
  return out;
}

/// Pengganti Text di seluruh aplikasi: menerjemahkan otomatis saat EN.
class XText extends StatelessWidget {
  const XText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.semanticsLabel,
  });
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final String? semanticsLabel;
  @override
  Widget build(BuildContext context) => Text(
    tx(data),
    style: style,
    textAlign: textAlign,
    maxLines: maxLines,
    overflow: overflow,
    softWrap: softWrap,
    semanticsLabel: semanticsLabel == null ? null : tx(semanticsLabel!),
  );
}

class RoleBadge extends StatelessWidget {
  const RoleBadge(this.role, {super.key, this.onDark = false});
  final String role;
  final bool onDark;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: onDark
          ? Colors.white.withValues(alpha: 0.18)
          : kYellow.withValues(alpha: 0.28),
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: onDark ? Colors.white54 : kYellow),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.badge_outlined,
          size: 14,
          color: onDark ? Colors.white : kInk,
        ),
        const SizedBox(width: 5),
        XText(
          roleLabel(role),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: onDark ? Colors.white : kInk,
          ),
        ),
      ],
    ),
  );
}

class RestrictedPage extends StatelessWidget {
  const RestrictedPage({super.key, required this.title, required this.role});
  final String title;
  final String role;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: XText(title)),
    body: Padding(
      padding: const EdgeInsets.all(20),
      child: EmptyState(
        icon: Icons.lock_outline,
        text:
            'Menu ini tidak tersedia untuk peran ${roleLabel(role)}. '
            'Minta Pemilik atau Admin bila Anda butuh akses.',
      ),
    ),
  );
}

// ---------- data ----------
typedef Rec = Map<String, dynamic>;

class Db {
  Db({
    required this.farms,
    required this.cols,
    required this.activeFarmId,
    required this.ai,
    List<Rec>? members,
    List<Rec>? invites,
    List<Rec>? tombstones,
  }) : members = members ?? [],
       invites = invites ?? [],
       tombstones = tombstones ?? [];
  List<Rec> farms;
  Map<String, List<Rec>> cols;
  String activeFarmId;
  Rec ai;
  List<Rec> members;
  List<Rec> invites;
  List<Rec> tombstones;

  static const keys = [
    'kandang',
    'produksi',
    'kesehatan',
    'gudang',
    'penjualan',
    'produkPos',
    'jurnal',
    'jadwal',
    'hargaTelur',
    'hutang',
    'karyawan',
    'absensi',
    'tugas',
    'afkir',
    'stokMutasi',
  ];

  Rec get farm => farms.firstWhere(
    (f) => f['id'] == activeFarmId,
    orElse: () => farms.first,
  );

  Map<String, dynamic> toJson() => {
    'farms': farms,
    'cols': cols,
    'activeFarmId': activeFarmId,
    'ai': ai,
    'members': members,
    'invites': invites,
    'tombstones': tombstones,
  };

  factory Db.fromJson(Map<String, dynamic> j) {
    List<Rec> recs(Object? v) => (v as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final rawCols = Map<String, dynamic>.from(j['cols'] as Map? ?? {});
    final farms = recs(j['farms']);
    final activeFarmId = '${j['activeFarmId'] ?? ''}';
    final cols = {for (final k in keys) k: recs(rawCols[k])};
    if (!rawCols.containsKey('produkPos')) {
      cols['produkPos'] = defaultProdukPos(
        activeFarmId.isNotEmpty
            ? activeFarmId
            : (farms.isEmpty ? 'farm-1' : '${farms.first['id']}'),
      );
    }
    return Db(
      farms: farms,
      cols: cols,
      activeFarmId: activeFarmId,
      ai: Map<String, dynamic>.from(j['ai'] as Map? ?? {}),
      members: recs(j['members']),
      invites: recs(j['invites']),
      tombstones: recs(j['tombstones']),
    );
  }

  static List<Rec> defaultProdukPos(String farmId) => [
    {
      'id': 'pp1',
      'farmId': farmId,
      'nama': 'Telur ayam (per kg)',
      'label': 'Telur per kg',
      'satuan': 'kg',
      'harga': 27000,
      'urutan': 1,
    },
    {
      'id': 'pp2',
      'farmId': farmId,
      'nama': 'Telur ayam (per tray)',
      'label': 'Telur per tray',
      'satuan': 'tray',
      'harga': 48000,
      'urutan': 2,
    },
    {
      'id': 'pp3',
      'farmId': farmId,
      'nama': 'Telur ayam (per butir)',
      'label': 'Telur per butir',
      'satuan': 'butir',
      'harga': 2000,
      'urutan': 3,
    },
    {
      'id': 'pp4',
      'farmId': farmId,
      'nama': 'Pupuk kandang',
      'label': 'Pupuk kandang',
      'satuan': 'karung',
      'harga': 15000,
      'urutan': 4,
    },
    {
      'id': 'pp5',
      'farmId': farmId,
      'nama': 'Ayam afkir',
      'label': 'Ayam afkir',
      'satuan': 'ekor',
      'harga': 45000,
      'urutan': 5,
    },
  ];

  factory Db.seed() {
    const f1 = 'farm-1';
    Rec r(String id, Map<String, dynamic> m) => {'id': id, 'farmId': f1, ...m};
    final produksi = <Rec>[];
    const butir = [812, 845, 830, 868, 891, 876, 902];
    for (var i = 0; i < 7; i++) {
      final b = butir[i];
      produksi.add(
        r('prod-$i', {
          'tanggal': daysAgo(6 - i),
          'kandang': 'Kandang A',
          'telurButir': b,
          'telurKg': double.parse((b * 0.062).toStringAsFixed(1)),
          'pakanKg': 112.0 + i,
          'ayamHidup': 980 - i,
          'mati': i % 3 == 0 ? 1 : 0,
          'afkir': 0,
        }),
      );
    }
    return Db(
      activeFarmId: f1,
      ai: {
        'baseUrl': 'https://api.openai.com/v1',
        'model': 'gpt-4o-mini',
        'apiKey': '',
      },
      farms: [
        {
          'id': f1,
          'nama': 'Peternakan Berkah Telur',
          'pemilik': 'Irfan',
          'lokasi': 'Batam, Kepulauan Riau',
          'telepon': '',
        },
      ],
      cols: {
        'kandang': [
          r('k1', {
            'nama': 'Kandang A',
            'tipe': 'Baterai',
            'kapasitas': 1200,
            'populasi': 974,
            'umurMinggu': 38,
            'status': 'Produksi',
            'lat': 1.1305,
            'lng': 104.0495,
            'tanggalMasuk': daysAgo(210),
          }),
          r('k2', {
            'nama': 'Kandang B',
            'tipe': 'Baterai',
            'kapasitas': 1000,
            'populasi': 862,
            'umurMinggu': 30,
            'status': 'Produksi',
            'lat': 1.1292,
            'lng': 104.0512,
            'tanggalMasuk': daysAgo(160),
          }),
          r('k3', {
            'nama': 'Kandang C',
            'tipe': 'Litter',
            'kapasitas': 600,
            'populasi': 540,
            'umurMinggu': 14,
            'status': 'Grower',
            'lat': 1.1318,
            'lng': 104.0521,
            'tanggalMasuk': daysAgo(98),
          }),
        ],
        'produksi': produksi,
        'kesehatan': [
          r('s1', {
            'jenis': 'Vaksin',
            'nama': 'ND-IB (tetes mata)',
            'kandang': 'Kandang A',
            'tanggal': daysAgo(12),
            'dosis': '1 tetes/ekor',
            'jumlah': 980,
            'biaya': 450000,
            'jadwalBerikut': daysAgo(-18),
            'catatan': 'Booster rutin',
          }),
          r('s2', {
            'jenis': 'Vitamin',
            'nama': 'Vitamin B kompleks',
            'kandang': 'Semua kandang',
            'tanggal': daysAgo(3),
            'dosis': '1 g/liter air',
            'jumlah': 2376,
            'biaya': 180000,
            'jadwalBerikut': daysAgo(-4),
            'catatan': 'Lewat air minum 3 hari',
          }),
          r('s3', {
            'jenis': 'Pemeriksaan',
            'nama': 'Cek bobot badan sampel',
            'kandang': 'Kandang B',
            'tanggal': daysAgo(1),
            'dosis': '-',
            'jumlah': 30,
            'biaya': 0,
            'jadwalBerikut': daysAgo(-13),
            'catatan': 'Rata-rata 1,82 kg',
          }),
        ],
        'gudang': [
          r('g1', {
            'nama': 'Pakan layer',
            'kategori': 'Pakan',
            'stok': 1850,
            'satuan': 'kg',
            'stokMin': 500,
            'hargaSatuan': 7200,
            'supplier': 'Distributor pakan lokal',
            'ambangHari': 7,
          }),
          r('g2', {
            'nama': 'Jagung giling',
            'kategori': 'Bahan pakan',
            'stok': 420,
            'satuan': 'kg',
            'stokMin': 300,
            'hargaSatuan': 5800,
            'supplier': 'Pasar grosir',
            'ambangHari': 7,
          }),
          r('g3', {
            'nama': 'Tray telur kertas',
            'kategori': 'Kemasan',
            'stok': 96,
            'satuan': 'ikat',
            'stokMin': 120,
            'hargaSatuan': 45000,
            'supplier': 'Toko kemasan',
          }),
          r('g4', {
            'nama': 'Vitamin B kompleks',
            'kategori': 'Obat dan vitamin',
            'stok': 8,
            'satuan': 'botol',
            'stokMin': 4,
            'hargaSatuan': 65000,
            'supplier': 'Poultry shop',
          }),
          r('g5', {
            'nama': 'Disinfektan kandang',
            'kategori': 'Sanitasi',
            'stok': 3,
            'satuan': 'liter',
            'stokMin': 5,
            'hargaSatuan': 85000,
            'supplier': 'Poultry shop',
          }),
        ],
        'produkPos': defaultProdukPos(f1),
        'penjualan': [
          r('j1', {
            'tanggal': todayIso(),
            'produk': 'Telur ayam (per kg)',
            'pembeli': 'Warung Bu Sari',
            'qty': 30,
            'satuan': 'kg',
            'harga': 27000,
            'diskon': 0,
            'bayar': 810000,
          }),
          r('j2', {
            'tanggal': todayIso(),
            'produk': 'Telur ayam (per tray)',
            'pembeli': 'Agen Pasar Pagi',
            'qty': 20,
            'satuan': 'tray',
            'harga': 48000,
            'diskon': 20000,
            'bayar': 1000000,
          }),
          r('j3', {
            'tanggal': daysAgo(1),
            'produk': 'Telur ayam (per kg)',
            'pembeli': 'Rumah makan',
            'qty': 45,
            'satuan': 'kg',
            'harga': 26500,
            'diskon': 0,
            'bayar': 1192500,
          }),
          r('j4', {
            'tanggal': daysAgo(2),
            'produk': 'Pupuk kandang',
            'pembeli': 'Petani sayur',
            'qty': 40,
            'satuan': 'karung',
            'harga': 15000,
            'diskon': 0,
            'bayar': 600000,
          }),
        ],
        'jurnal': [
          r('u1', {
            'tanggal': todayIso(),
            'tipe': 'Pemasukan',
            'kategori': 'Penjualan telur',
            'keterangan': 'Penjualan hari ini',
            'jumlah': 1750000,
            'metode': 'Tunai',
          }),
          r('u2', {
            'tanggal': daysAgo(1),
            'tipe': 'Pengeluaran',
            'kategori': 'Pakan',
            'keterangan': 'Beli pakan layer 500 kg',
            'jumlah': 3600000,
            'metode': 'Transfer',
          }),
          r('u3', {
            'tanggal': daysAgo(1),
            'tipe': 'Pemasukan',
            'kategori': 'Penjualan telur',
            'keterangan': 'Rumah makan',
            'jumlah': 1192500,
            'metode': 'Transfer',
          }),
          r('u4', {
            'tanggal': daysAgo(3),
            'tipe': 'Pengeluaran',
            'kategori': 'Kesehatan',
            'keterangan': 'Vitamin dan vaksin',
            'jumlah': 630000,
            'metode': 'Tunai',
          }),
          r('u5', {
            'tanggal': daysAgo(4),
            'tipe': 'Pengeluaran',
            'kategori': 'Operasional',
            'keterangan': 'Listrik dan air',
            'jumlah': 420000,
            'metode': 'Transfer',
          }),
          r('u6', {
            'tanggal': daysAgo(5),
            'tipe': 'Pemasukan',
            'kategori': 'Lainnya',
            'keterangan': 'Penjualan pupuk kandang',
            'jumlah': 600000,
            'metode': 'Tunai',
          }),
        ],
        'jadwal': [
          r('jd1', {
            'tanggal': daysAgo(-2),
            'jenis': 'Vaksin',
            'nama': 'Booster ND-IB',
            'kandang': 'Kandang A',
            'dosis': '1 tetes/ekor',
            'status': 'Belum',
            'catatan': 'Siapkan vaksin pagi hari',
          }),
          r('jd2', {
            'tanggal': daysAgo(-5),
            'jenis': 'Obat',
            'nama': 'Obat cacing',
            'kandang': 'Semua kandang',
            'dosis': 'Sesuai label produk',
            'status': 'Belum',
            'catatan': 'Lewat pakan',
          }),
          r('jd3', {
            'tanggal': daysAgo(6),
            'jenis': 'Vitamin',
            'nama': 'Vitamin B kompleks',
            'kandang': 'Semua kandang',
            'dosis': '1 g/liter air',
            'status': 'Selesai',
            'catatan': 'Sudah diberikan 3 hari',
          }),
        ],
        'hargaTelur': [
          for (var i = 0; i < 7; i++)
            r('ht$i', {
              'tanggal': daysAgo(6 - i),
              'hargaPerKg': 25800 + i * 200,
              'hargaPerTray': 46000 + i * 350,
              'sumber': 'Pasar / agen lokal',
              'catatan': '',
            }),
        ],
        'hutang': [
          r('hp1', {
            'tanggal': daysAgo(2),
            'jenis': 'Piutang',
            'pihak': 'Warung Bu Sari',
            'keterangan': 'Telur 30 kg belum dibayar penuh',
            'jumlah': 810000,
            'dibayar': 300000,
            'jatuhTempo': daysAgo(-3),
            'status': 'Sebagian',
          }),
          r('hp2', {
            'tanggal': daysAgo(4),
            'jenis': 'Hutang',
            'pihak': 'Distributor pakan lokal',
            'keterangan': 'Pakan layer 500 kg',
            'jumlah': 3600000,
            'dibayar': 0,
            'jatuhTempo': daysAgo(-6),
            'status': 'Belum lunas',
          }),
          r('hp3', {
            'tanggal': daysAgo(9),
            'jenis': 'Piutang',
            'pihak': 'Rumah makan',
            'keterangan': 'Telur 45 kg',
            'jumlah': 1192500,
            'dibayar': 1192500,
            'jatuhTempo': daysAgo(2),
            'status': 'Lunas',
          }),
        ],
        'karyawan': [
          r('kr1', {
            'nama': 'Budi Santoso',
            'jabatan': 'Penjaga kandang',
            'telepon': '',
            'gaji': 2500000,
            'status': 'Aktif',
            'tanggalMasuk': daysAgo(300),
          }),
          r('kr2', {
            'nama': 'Sari Wulandari',
            'jabatan': 'Admin dan penjualan',
            'telepon': '',
            'gaji': 2700000,
            'status': 'Aktif',
            'tanggalMasuk': daysAgo(180),
          }),
        ],
        'absensi': [
          r('ab1', {
            'tanggal': todayIso(),
            'karyawan': 'Budi Santoso',
            'status': 'Hadir',
            'jamMasuk': '06:00',
            'jamPulang': '',
            'catatan': '',
          }),
          r('ab2', {
            'tanggal': todayIso(),
            'karyawan': 'Sari Wulandari',
            'status': 'Hadir',
            'jamMasuk': '07:00',
            'jamPulang': '',
            'catatan': '',
          }),
        ],
        'tugas': [
          r('tg1', {
            'tanggal': todayIso(),
            'karyawan': 'Budi Santoso',
            'tugas': 'Ambil telur dan catat produksi Kandang A',
            'kandang': 'Kandang A',
            'status': 'Berjalan',
            'catatan': '',
          }),
          r('tg2', {
            'tanggal': daysAgo(-1),
            'karyawan': 'Sari Wulandari',
            'tugas': 'Timbang stok pakan dan tray',
            'kandang': 'Semua kandang',
            'status': 'Belum',
            'catatan': '',
          }),
        ],
        'stokMutasi': [
          r('sm1', {
            'tanggal': daysAgo(1),
            'barang': 'Pakan layer',
            'jenis': 'Masuk',
            'jumlah': 500,
            'satuan': 'kg',
            'hargaSatuan': 7200,
            'keterangan': 'Pembelian pakan layer',
          }),
          r('sm2', {
            'tanggal': todayIso(),
            'barang': 'Pakan layer',
            'jenis': 'Keluar',
            'jumlah': 118,
            'satuan': 'kg',
            'hargaSatuan': 7200,
            'keterangan': 'Pemakaian pakan hari ini',
          }),
          r('sm3', {
            'tanggal': daysAgo(2),
            'barang': 'Tray telur kertas',
            'jenis': 'Masuk',
            'jumlah': 50,
            'satuan': 'ikat',
            'hargaSatuan': 45000,
            'keterangan': 'Pembelian tray',
          }),
          r('sm4', {
            'tanggal': todayIso(),
            'barang': 'Tray telur kertas',
            'jenis': 'Keluar',
            'jumlah': 20,
            'satuan': 'ikat',
            'hargaSatuan': 45000,
            'keterangan': 'Kemasan penjualan',
          }),
          r('sm5', {
            'tanggal': todayIso(),
            'barang': 'Jagung giling',
            'jenis': 'Keluar',
            'jumlah': 30,
            'satuan': 'kg',
            'hargaSatuan': 5800,
            'keterangan': 'Campuran pakan',
          }),
        ],
        'afkir': [
          r('af1', {
            'tanggal': daysAgo(20),
            'kandang': 'Kandang A',
            'jumlah': 25,
            'hargaPerEkor': 45000,
            'pembeli': 'Pedagang ayam',
            'catatan': 'Ayam tidak produktif',
          }),
        ],
      },
    );
  }
}

const kPrimaryOnlyMsg =
    'Hanya HP utama yang bisa mengubah HP utama dan menghapus perangkat login lain.';
bool kIsPrimaryDevice = true;

class Store extends ChangeNotifier {
  bool get isPrimaryDevice => kIsPrimaryDevice;
  bool get canManageImportant => kIsPrimaryDevice;
  Db db = Db.seed();
  bool loaded = false;
  List<Rec> accounts = [];
  String? sessionEmail;
  Set<String> readAlertKeys = {};
  // v1.3.0 pengaturan perangkat
  bool darkMode = false;
  String themeStyle = 'klasik'; // klasik | liquid
  String lang = 'id';
  bool notifVaksin = true;
  bool notifStok = true;
  String? previewRole;
  String? lastSyncAt;
  String? syncWorkspaceId;
  String? syncStatus;
  static const _key = 'xerafarm_db_v1';
  static const _authKey = 'xerafarm_accounts_v1';
  static const _sessionKey = 'xerafarm_session_v1';
  Rec? get user {
    for (final a in accounts) {
      if (a['email'] == sessionEmail) return a;
    }
    return null;
  }

  bool get loggedIn => user != null;
  String get role {
    final r = '${user?['role'] ?? ''}';
    return kRoles.contains(r) ? r : 'pemilik';
  }

  /// Peran efektif: pratinjau hanya boleh menurunkan akses.
  String get effectiveRole {
    final pv = previewRole;
    if (pv != null && roleRank(role) >= 2 && roleRank(pv) <= roleRank(role)) {
      return pv;
    }
    return role;
  }

  bool can(String menu) => roleCan(effectiveRole, menu);
  bool canEdit(String menu) => roleCanEdit(effectiveRole, menu);
  bool get isOwnerAdmin => roleRank(effectiveRole) >= 2;

  Future<void> _persistSettings() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('xf_dark', darkMode);
    await p.setString('xf_theme_style', themeStyle);
    await p.setString('xf_lang', lang);
    await p.setBool('xf_notif_vaksin', notifVaksin);
    await p.setBool('xf_notif_stok', notifStok);
    if (lastSyncAt == null) {
      await p.remove('xf_last_sync');
    } else {
      await p.setString('xf_last_sync', lastSyncAt!);
    }
    if (syncWorkspaceId == null) {
      await p.remove('xf_sync_ws');
    } else {
      await p.setString('xf_sync_ws', syncWorkspaceId!);
    }
  }

  void setDark(bool v) {
    darkMode = v;
    _persistSettings();
    notifyListeners();
  }

  void setThemeStyle(String v) {
    themeStyle = v == 'liquid' ? 'liquid' : 'klasik';
    _persistSettings();
    notifyListeners();
  }

  void setLang(String v) {
    lang = v == 'en' ? 'en' : 'id';
    _lang = lang;
    _persistSettings();
    notifyListeners();
  }

  void touch() => notifyListeners();

  void setPreviewRole(String? r) {
    previewRole =
        (r != null && roleRank(role) >= 2 && roleRank(r) < roleRank(role))
        ? r
        : null;
    notifyListeners();
  }

  String _hash(String email, String password) {
    var h = 5381;
    final src = 'xerafarm:$email:$password';
    for (var r = 0; r < 5000; r++) {
      for (final c in src.codeUnits) {
        h = ((h << 5) + h + c) & 0x7fffffff;
      }
    }
    return h.toRadixString(16);
  }

  Future<void> _persistAuth() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_authKey, jsonEncode(accounts));
    if (sessionEmail == null) {
      await p.remove(_sessionKey);
    } else {
      await p.setString(_sessionKey, sessionEmail!);
    }
  }

  String? register({
    required String name,
    required String email,
    required String password,
    required String farmName,
    String inviteCode = '',
  }) {
    email = email.trim().toLowerCase();
    if (accounts.any((a) => a['email'] == email))
      return 'Email sudah terdaftar. Silakan masuk.';
    Rec? invite;
    if (inviteCode.trim().isNotEmpty) {
      final found = findInvite(inviteCode);
      if (found == null) return 'Kode undangan tidak ditemukan.';
      final err = inviteError(found, email);
      if (err != null) return err;
      invite = found;
    }
    final newRole = invite == null ? 'pemilik' : '${invite['role']}';
    final farmLabel = invite == null
        ? farmName.trim()
        : '${invite['farmName'] ?? db.farm['nama']}';
    accounts.add({
      'name': name.trim(),
      'email': email,
      'passwordHash': _hash(email, password),
      'farmName': farmLabel,
      'role': newRole,
    });
    sessionEmail = email;
    accounts.last['sessionStartedAt'] = DateTime.now().toIso8601String();
    if (invite == null) {
      final farm = db.farm;
      farm['nama'] = farmName.trim();
      farm['pemilik'] = name.trim();
    } else {
      invite['status'] = 'accepted';
      invite['acceptedAt'] = DateTime.now().toIso8601String();
      invite['acceptedBy'] = email;
      if ('${invite['farmId'] ?? ''}'.isNotEmpty &&
          db.farms.any((f) => f['id'] == invite!['farmId'])) {
        db.activeFarmId = '${invite['farmId']}';
      }
    }
    _ensureMember(email, name.trim(), newRole);
    _persistAuth();
    save();
    return null;
  }

  void _ensureMember(String email, String name, String memberRole) {
    final i = db.members.indexWhere(
      (m) =>
          '${m['email']}'.toLowerCase() == email.toLowerCase() &&
          '${m['farmId']}' == db.activeFarmId,
    );
    final rec = <String, dynamic>{
      'id': i >= 0 ? db.members[i]['id'] : newId(),
      'farmId': db.activeFarmId,
      'email': email.toLowerCase(),
      'name': name,
      'role': memberRole,
      'status': 'active',
      'joinedAt': i >= 0
          ? db.members[i]['joinedAt']
          : DateTime.now().toIso8601String(),
      'updatedAt': DateTime.now().toIso8601String(),
    };
    if (i >= 0) {
      db.members[i] = rec;
    } else {
      db.members.add(rec);
    }
  }

  List<Rec> get farmMembers =>
      db.members.where((m) => '${m['farmId']}' == db.activeFarmId).toList();
  List<Rec> get farmInvites =>
      db.invites.where((m) => '${m['farmId']}' == db.activeFarmId).toList()
        ..sort((a, b) => '${b['createdAt']}'.compareTo('${a['createdAt']}'));

  String inviteStatus(Rec inv) {
    var st = '${inv['status'] ?? 'pending'}';
    if (st == 'pending') {
      final exp = DateTime.tryParse('${inv['expiresAt'] ?? ''}');
      if (exp != null && exp.isBefore(DateTime.now())) st = 'expired';
    }
    return st;
  }

  Rec? findInvite(String code) {
    final c = code.trim().toUpperCase();
    for (final inv in db.invites) {
      if ('${inv['code']}'.toUpperCase() == c) return inv;
    }
    return null;
  }

  String? inviteError(Rec inv, String email) {
    final st = inviteStatus(inv);
    if (st == 'accepted') return 'Kode undangan sudah dipakai.';
    if (st == 'revoked') return 'Kode undangan sudah dicabut.';
    if (st == 'expired') return 'Kode undangan sudah kedaluwarsa.';
    if ('${inv['email']}'.toLowerCase() != email.trim().toLowerCase()) {
      return 'Kode undangan ini untuk email ${inv['email']}. '
          'Daftar/masuk memakai email itu.';
    }
    return null;
  }

  static String makeInviteCode([math.Random? rng]) {
    final r = rng ?? math.Random.secure();
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    String part() =>
        List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
    return 'XF-${part()}-${part()}';
  }

  /// Buat undangan lokal. Mengembalikan (undangan, error).
  (Rec?, String?) createInvite(String email, String inviteRole) {
    if (!can('invite')) return (null, 'Peran Anda tidak bisa mengundang.');
    email = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return (null, 'Format email belum benar.');
    }
    if (inviteRole == 'pemilik') {
      return (
        null,
        'Peran Pemilik tidak bisa diundang. Pilih Admin, Kasir, atau Karyawan Kandang.',
      );
    }
    if (!kRoles.contains(inviteRole)) return (null, 'Peran tidak dikenal.');
    if (farmMembers.any(
      (m) => '${m['email']}' == email && '${m['status']}' == 'active',
    )) {
      return (null, 'Email itu sudah menjadi anggota peternakan ini.');
    }
    // cabut undangan pending lama untuk email yang sama
    for (final inv in farmInvites) {
      if ('${inv['email']}' == email && inviteStatus(inv) == 'pending') {
        inv['status'] = 'revoked';
      }
    }
    final inv = <String, dynamic>{
      'id': newId(),
      'farmId': db.activeFarmId,
      'farmName': '${db.farm['nama']}',
      'email': email,
      'role': inviteRole,
      'code': makeInviteCode(),
      'status': 'pending',
      'createdAt': DateTime.now().toIso8601String(),
      'expiresAt': DateTime.now()
          .add(const Duration(days: 7))
          .toIso8601String(),
      'createdBy': sessionEmail ?? '',
      'updatedAt': DateTime.now().toIso8601String(),
    };
    db.invites.add(inv);
    save();
    return (inv, null);
  }

  String inviteShareText(Rec inv) =>
      'Halo, Anda diundang bergabung ke ${inv['farmName']} di XeraFarm '
      'sebagai ${roleLabel('${inv['role']}')}.\n'
      'Kode undangan: ${inv['code']}\n'
      'Cara pakai: buka XeraFarm, pilih Daftar, isi nama, email '
      '${inv['email']}, kata sandi, lalu masukkan kode undangan di atas. '
      'Kode berlaku sampai ${dateId('${inv['expiresAt']}'.substring(0, 10))}.';

  String? revokeInvite(String id) {
    if (!can('invite')) return 'Peran Anda tidak bisa mencabut undangan.';
    for (final inv in db.invites) {
      if ('${inv['id']}' == id) {
        inv['status'] = 'revoked';
        inv['updatedAt'] = DateTime.now().toIso8601String();
        save();
        return null;
      }
    }
    return 'Undangan tidak ditemukan.';
  }

  /// Terima undangan untuk akun yang sedang masuk.
  String? acceptInvite(String code) {
    final u = user;
    if (u == null) return 'Masuk dulu, lalu terima undangan.';
    final inv = findInvite(code);
    if (inv == null) return 'Kode undangan tidak ditemukan di perangkat ini.';
    final err = inviteError(inv, '${u['email']}');
    if (err != null) return err;
    inv['status'] = 'accepted';
    inv['acceptedAt'] = DateTime.now().toIso8601String();
    inv['acceptedBy'] = '${u['email']}';
    if ('${inv['farmId'] ?? ''}'.isNotEmpty &&
        db.farms.any((f) => f['id'] == inv['farmId'])) {
      db.activeFarmId = '${inv['farmId']}';
    }
    u['role'] = '${inv['role']}';
    u.remove('accessRevoked');
    _ensureMember('${u['email']}', '${u['name']}', '${inv['role']}');
    _persistAuth();
    save();
    return null;
  }

  String? changeMemberRole(String memberId, String newRole) {
    if (!can('invite')) return 'Peran Anda tidak bisa mengubah peran.';
    if (newRole == 'pemilik') {
      return 'Peran Pemilik tidak bisa diberikan lewat menu ini.';
    }
    for (final m in db.members) {
      if ('${m['id']}' == memberId) {
        if ('${m['role']}' == 'pemilik') {
          return 'Peran Pemilik tidak bisa diubah.';
        }
        m['role'] = newRole;
        m['updatedAt'] = DateTime.now().toIso8601String();
        for (final a in accounts) {
          if ('${a['email']}' == '${m['email']}') a['role'] = newRole;
        }
        _persistAuth();
        save();
        return null;
      }
    }
    return 'Anggota tidak ditemukan.';
  }

  String? removeMember(String memberId) {
    if (!can('invite')) return 'Peran Anda tidak bisa mengeluarkan anggota.';
    Rec? target;
    for (final m in db.members) {
      if ('${m['id']}' == memberId) target = m;
    }
    if (target == null) return 'Anggota tidak ditemukan.';
    if ('${target['role']}' == 'pemilik') {
      return 'Pemilik tidak bisa dikeluarkan.';
    }
    if ('${target['email']}' == sessionEmail) {
      return 'Anda tidak bisa mengeluarkan diri sendiri.';
    }
    target['status'] = 'removed';
    target['updatedAt'] = DateTime.now().toIso8601String();
    for (final a in accounts) {
      if ('${a['email']}' == '${target['email']}') {
        a['accessRevoked'] = true;
      }
    }
    _persistAuth();
    save();
    return null;
  }

  String? login(String email, String password, {String inviteCode = ''}) {
    email = email.trim().toLowerCase();
    Rec? found;
    for (final a in accounts) {
      if (a['email'] == email) found = a;
    }
    if (found == null) return 'Akun tidak ditemukan. Daftar dulu ya.';
    if (found['passwordHash'] != _hash(email, password))
      return 'Kata sandi salah.';
    if (found['accessRevoked'] == true && inviteCode.trim().isEmpty) {
      return 'Akses akun ini sudah dicabut Pemilik/Admin. '
          'Minta kode undangan baru bila perlu.';
    }
    sessionEmail = email;
    found['sessionStartedAt'] = DateTime.now().toIso8601String();
    _persistAuth();
    notifyListeners();
    if (inviteCode.trim().isNotEmpty) {
      final err = acceptInvite(inviteCode);
      if (err != null) return err;
    }
    return null;
  }

  String? resetPassword(String email, String password) {
    email = email.trim().toLowerCase();
    for (final a in accounts) {
      if (a['email'] == email) {
        a['passwordHash'] = _hash(email, password);
        _persistAuth();
        notifyListeners();
        return null;
      }
    }
    return 'Email tidak ditemukan di perangkat ini.';
  }

  void logout() {
    user?.remove('sessionStartedAt');
    sessionEmail = null;
    _persistAuth();
    notifyListeners();
  }

  void logoutAll() => logout();
  String? changePassword(String oldPw, String newPw) {
    final u = user;
    if (u == null) return 'Belum masuk.';
    if (u['passwordHash'] != _hash('${u['email']}', oldPw))
      return 'Kata sandi lama salah.';
    if (newPw.length < 6) return 'Kata sandi baru minimal 6 karakter.';
    u['passwordHash'] = _hash('${u['email']}', newPw);
    _persistAuth();
    notifyListeners();
    return null;
  }

  String get referralCode {
    final email = '${user?['email'] ?? 'xerafarm'}';
    var h = 0;
    for (final c in email.codeUnits) {
      h = (h * 31 + c) & 0xffffff;
    }
    return 'XERA-${h.toRadixString(36).toUpperCase().padLeft(5, '0')}';
  }

  void saveAccountField(String key, Object? value) {
    final u = user;
    if (u == null) return;
    if (value == null) {
      u.remove(key);
    } else {
      u[key] = value;
    }
    _persistAuth();
    notifyListeners();
  }

  void deleteAccount() {
    if (!roleCan(role, 'hapusAkun')) return;
    final email = sessionEmail;
    accounts.removeWhere((a) => a['email'] == email);
    sessionEmail = null;
    _persistAuth();
    notifyListeners();
  }

  void updateProfile(String name, String farmName) {
    final u = user;
    if (u == null) return;
    u['name'] = name.trim();
    u['farmName'] = farmName.trim();
    db.farm['nama'] = farmName.trim();
    db.farm['pemilik'] = name.trim();
    _persistAuth();
    save();
  }

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw != null && raw.isNotEmpty) {
        final parsed = Db.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        if (parsed.farms.isNotEmpty) db = parsed;
      }
      final rawAuth = p.getString(_authKey);
      if (rawAuth != null && rawAuth.isNotEmpty) {
        accounts = (jsonDecode(rawAuth) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
      sessionEmail = p.getString(_sessionKey);
      if (user == null) sessionEmail = null;
      readAlertKeys = (p.getStringList('xf_read_alerts_v1') ?? []).toSet();
      darkMode = p.getBool('xf_dark') ?? false;
      themeStyle = p.getString('xf_theme_style') == 'liquid'
          ? 'liquid'
          : 'klasik';
      lang = p.getString('xf_lang') ?? 'id';
      _lang = lang;
      notifVaksin = p.getBool('xf_notif_vaksin') ?? true;
      notifStok = p.getBool('xf_notif_stok') ?? true;
      final devId = p.getString('xf_device_id') ?? '';
      final primId = p.getString('xf_primary_device_id') ?? '';
      kIsPrimaryDevice = primId.isEmpty || primId == devId;
      lastSyncAt = p.getString('xf_last_sync');
      syncWorkspaceId = p.getString('xf_sync_ws');
      // Migrasi v1.3.0: akun lama tanpa peran = Pemilik, buat baris anggota.
      for (final a in accounts) {
        if (!kRoles.contains('${a['role'] ?? ''}')) a['role'] = 'pemilik';
        _ensureMember('${a['email']}', '${a['name']}', '${a['role']}');
      }
    } catch (_) {
      // Data rusak: tetap pakai data contoh.
    }
    loaded = true;
    notifyListeners();
    NotifService.scheduleAll(this);
  }

  Future<void> _persist() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(db.toJson()));
  }

  Future<void> save() async {
    notifyListeners();
    await _persist();
    // Jadwalkan ulang pengingat lokal (jadwal vaksin/stok bisa berubah).
    NotifService.scheduleAll(this);
  }

  List<Rec> of(String col) =>
      db.cols[col]!.where((e) => e['farmId'] == db.activeFarmId).toList();

  bool upsert(String col, Rec rec) {
    final list = db.cols[col]!;
    final i = list.indexWhere((e) => e['id'] == rec['id']);
    rec['farmId'] = db.activeFarmId;
    rec['updatedAt'] = DateTime.now().toIso8601String();
    db.tombstones.removeWhere(
      (t) => t['collection'] == col && '${t['recordId']}' == '${rec['id']}',
    );
    if (i >= 0) {
      list[i] = rec;
    } else {
      list.insert(0, rec);
    }
    save();
    return true;
  }

  Future<bool> remove(String col, String id) async {
    final before = db.cols[col]!.length;
    db.cols[col]!.removeWhere((e) => '${e['id']}' == id);
    final removed = db.cols[col]!.length < before;
    if (removed) {
      db.tombstones.removeWhere(
        (t) => t['collection'] == col && '${t['recordId']}' == id,
      );
      db.tombstones.add({
        'collection': col,
        'recordId': id,
        'farmId': db.activeFarmId,
        'deletedAt': DateTime.now().toIso8601String(),
      });
    }
    await save();
    return removed;
  }

  Rec? productByBarcode(String code) {
    final c = code.trim();
    if (c.isEmpty) return null;
    for (final e in of('produkPos')) {
      if ('${e['barcode'] ?? ''}'.trim() == c) return e;
    }
    return null;
  }

  // ---- langganan Bisnis (status jujur, tanpa transaksi karangan) ----
  Rec get subscription {
    final v = user?['subscription'];
    return v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  }

  String get subscriptionStatus =>
      '${subscription['status'] ?? 'Gratis (lokal)'}';
  bool get subscriptionActive => subscription['active'] == true;

  Rec startCheckout(String plan, String provider, String checkoutUrl) {
    final order = <String, dynamic>{
      'plan': plan,
      'provider': provider,
      'checkoutUrl': checkoutUrl,
      'orderId':
          'XF-${DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase()}',
      'status': 'Menunggu pembayaran, belum terkonfirmasi gateway',
      'active': false,
      'createdAt': DateTime.now().toIso8601String(),
    };
    saveAccountField('subscription', order);
    return order;
  }

  // ---- jadwal notifikasi lokal (murni, bisa diuji) ----
  List<Rec> notificationSchedule({DateTime? now}) {
    final n = now ?? DateTime.now();
    final out = <Rec>[];
    void add(String id, String title, String body, DateTime at) {
      if (at.isAfter(n)) {
        out.add({
          'id': id,
          'title': title,
          'body': body,
          'atMillis': at.millisecondsSinceEpoch,
        });
      }
    }

    if (notifVaksin) {
      for (final e in of('jadwal')) {
        if ('${e['status']}' == 'Selesai') continue;
        final d = DateTime.tryParse('${e['tanggal']}');
        if (d == null) continue;
        add(
          'jadwal-h1-${e['id']}',
          'Besok: ${e['jenis']} ${e['nama']}',
          '${e['kandang']} pada ${dateId('${e['tanggal']}')}. Siapkan kebutuhan dari sekarang.',
          DateTime(d.year, d.month, d.day - 1, 7),
        );
        add(
          'jadwal-h-${e['id']}',
          'Hari ini: ${e['jenis']} ${e['nama']}',
          '${e['kandang']} - dosis ${e['dosis']}.',
          DateTime(d.year, d.month, d.day, 6),
        );
      }
      for (final e in of('kesehatan')) {
        final d = DateTime.tryParse('${e['jadwalBerikut'] ?? ''}');
        if (d == null) continue;
        add(
          'sehat-${e['id']}',
          'Jadwal berikutnya: ${e['nama']}',
          '${e['jenis']} di ${e['kandang']} pada ${dateId('${e['jadwalBerikut']}')}.',
          DateTime(d.year, d.month, d.day - 1, 7),
        );
      }
    }
    if (notifStok) {
      final besok = DateTime(n.year, n.month, n.day + 1, 7);
      for (final e in stokMenipis) {
        add(
          'stok-${e['id']}',
          'Stok ${e['nama']} menipis',
          'Sisa ${groupNum(dv(e['stok']))} ${e['satuan']} (minimum ${groupNum(dv(e['stokMin']))}).',
          besok,
        );
      }
    }
    out.sort((a, b) => iv(a['atMillis']).compareTo(iv(b['atMillis'])));
    return out;
  }

  // ---- sinkron Supabase: payload & gabung (murni, bisa diuji) ----
  List<Rec> syncPayload(String workspaceId) {
    final rows = <Rec>[];
    void row(String collection, Rec data, {bool deleted = false}) {
      rows.add({
        'workspace_id': workspaceId,
        'collection': collection,
        'record_id': '${data['id'] ?? data['recordId']}',
        'data': data,
        'deleted': deleted,
        'updated_at':
            '${data['updatedAt'] ?? data['deletedAt'] ?? DateTime.now().toIso8601String()}',
      });
    }

    for (final f in db.farms) {
      if ('${f['id']}' == db.activeFarmId) row('__farm', f);
    }
    for (final col in Db.keys) {
      for (final e in of(col)) {
        row(col, e);
      }
    }
    for (final m in farmMembers) {
      row('__member', m);
    }
    for (final inv in farmInvites) {
      // Kode undangan tidak dikirim mentah ke server.
      row('__invite', {...inv, 'code': ''});
    }
    for (final t in db.tombstones) {
      if ('${t['farmId']}' == db.activeFarmId) {
        row('${t['collection']}', t, deleted: true);
      }
    }
    return rows;
  }

  /// Gabung baris server ke lokal. Menang = updated_at paling baru per data.
  int applySyncRows(List<Rec> rows) {
    var changed = 0;
    bool newer(String? a, String? b) => (a ?? '').compareTo(b ?? '') > 0;
    for (final row in rows) {
      final col = '${row['collection']}';
      final data = row['data'] is Map
          ? Map<String, dynamic>.from(row['data'] as Map)
          : <String, dynamic>{};
      if ('${row['updated_at'] ?? ''}'.isNotEmpty) {
        data['updatedAt'] = '${row['updated_at']}';
      }
      final rid = '${row['record_id']}';
      final deleted = row['deleted'] == true;
      if (col == '__farm') {
        if (deleted) continue;
        final i = db.farms.indexWhere((f) => '${f['id']}' == rid);
        if (i >= 0) {
          if (newer(
            '${row['updated_at']}',
            '${db.farms[i]['updatedAt'] ?? ''}',
          )) {
            db.farms[i] = data;
            changed++;
          }
        } else {
          db.farms.add(data);
          changed++;
        }
        continue;
      }
      if (col == '__member' || col == '__invite') {
        final list = col == '__member' ? db.members : db.invites;
        final i = list.indexWhere((e) => '${e['id']}' == rid);
        if (deleted) {
          if (i >= 0) {
            list.removeAt(i);
            changed++;
          }
        } else if (i >= 0) {
          if (newer('${row['updated_at']}', '${list[i]['updatedAt'] ?? ''}')) {
            final keepCode = list[i]['code'];
            list[i] = data;
            if (col == '__invite' && '${data['code'] ?? ''}'.isEmpty) {
              list[i]['code'] = keepCode;
            }
            changed++;
          }
        } else {
          list.add(data);
          changed++;
        }
        continue;
      }
      if (!Db.keys.contains(col)) continue;
      final list = db.cols[col]!;
      final i = list.indexWhere((e) => '${e['id']}' == rid);
      if (deleted) {
        if (i >= 0 &&
            !newer('${list[i]['updatedAt'] ?? ''}', '${row['updated_at']}')) {
          list.removeAt(i);
          changed++;
        }
      } else if (i >= 0) {
        if (newer('${row['updated_at']}', '${list[i]['updatedAt'] ?? ''}')) {
          list[i] = data;
          changed++;
        }
      } else {
        list.add(data);
        changed++;
      }
    }
    if (changed > 0) save();
    return changed;
  }

  // KPI turunan
  int get populasi => of('kandang').fold(0, (a, e) => a + iv(e['populasi']));
  List<Rec> get produksiUrut =>
      [...of('produksi')]
        ..sort((a, b) => '${a['tanggal']}'.compareTo('${b['tanggal']}'));
  Rec? get produksiTerakhir => produksiUrut.isEmpty ? null : produksiUrut.last;
  double hdpOf(Rec? p) => p == null || dv(p['ayamHidup']) == 0
      ? 0
      : dv(p['telurButir']) / dv(p['ayamHidup']) * 100;
  double fcrOf(Rec? p) => p == null || dv(p['telurKg']) == 0
      ? 0
      : dv(p['pakanKg']) / dv(p['telurKg']);
  double penjualanHariIni() =>
      of('penjualan')
          .where((e) => e['tanggal'] == todayIso())
          .fold(0.0, (a, e) => a + totalJual(e));
  List<Rec> get stokMenipis =>
      of('gudang').where((e) => dv(e['stok']) <= dv(e['stokMin'])).toList();
  double jurnalTotal(String tipe) =>
      of('jurnal')
          .where((e) => e['tipe'] == tipe)
          .fold(0.0, (a, e) => a + dv(e['jumlah']));
  List<Rec> get produkPosUrut => [...of('produkPos')]
    ..sort((a, b) {
      final u = dv(a['urutan']).compareTo(dv(b['urutan']));
      return u != 0 ? u : '${a['label']}'.compareTo('${b['label']}');
    });
  List<Rec> penjualanPada(String iso) =>
      of('penjualan').where((e) => '${e['tanggal']}' == iso).toList();
  double penjualanPadaTotal(String iso) =>
      penjualanPada(iso).fold(0.0, (a, e) => a + totalJual(e));
  List<Rec> jurnalPada(String iso) =>
      of('jurnal').where((e) => '${e['tanggal']}' == iso).toList();
  double jurnalPadaTotal(String iso, String tipe) =>
      jurnalPada(iso)
          .where((e) => e['tipe'] == tipe)
          .fold(0.0, (a, e) => a + dv(e['jumlah']));

  // --- v1.2.0 ---
  List<Rec> jadwalAkanDatang({int hari = 7}) {
    final batas = isoOf(DateTime.now().add(Duration(days: hari)));
    final list =
        of('jadwal')
            .where(
              (e) =>
                  '${e['status']}' != 'Selesai' &&
                  '${e['tanggal']}'.compareTo(batas) <= 0,
            )
            .toList()
          ..sort((a, b) => '${a['tanggal']}'.compareTo('${b['tanggal']}'));
    return list;
  }

  List<Rec> kesehatanAkanDatang({int hari = 7}) {
    final batas = isoOf(DateTime.now().add(Duration(days: hari)));
    return of('kesehatan')
        .where(
          (e) =>
              '${e['jadwalBerikut']}'.isNotEmpty &&
              '${e['jadwalBerikut']}'.compareTo(batas) <= 0,
        )
        .toList()
      ..sort(
        (a, b) => '${a['jadwalBerikut']}'.compareTo('${b['jadwalBerikut']}'),
      );
  }

  double get rataPakanHarian {
    final p = produksiUrut;
    if (p.isEmpty) return 0;
    final last = p.length <= 7 ? p : p.sublist(p.length - 7);
    return last.fold(0.0, (a, e) => a + dv(e['pakanKg'])) / last.length;
  }

  double estimasiHariPakan(Rec e) {
    final r = rataPakanHarian;
    if (r <= 0) return double.infinity;
    return dv(e['stok']) / r;
  }

  bool pakanMenipis(Rec e) {
    final kat = '${e['kategori']}';
    if (kat != 'Pakan' && kat != 'Bahan pakan') return false;
    final ambang = dv(e['ambangHari']) > 0 ? dv(e['ambangHari']) : 7;
    return dv(e['stok']) <= dv(e['stokMin']) || estimasiHariPakan(e) <= ambang;
  }

  List<Rec> get stokPakanMenipis => of('gudang').where(pakanMenipis).toList();
  List<Rec> get hargaTelurUrut =>
      [...of('hargaTelur')]
        ..sort((a, b) => '${a['tanggal']}'.compareTo('${b['tanggal']}'));
  Rec? get hargaTelurTerbaru =>
      hargaTelurUrut.isEmpty ? null : hargaTelurUrut.last;
  double sisaHutang(Rec e) => math.max(0, dv(e['jumlah']) - dv(e['dibayar']));
  double totalBelumLunas(String jenis) =>
      of('hutang')
          .where((e) => e['jenis'] == jenis && '${e['status']}' != 'Lunas')
          .fold(0.0, (a, e) => a + sisaHutang(e));
  int umurProduksiMinggu(Rec kandang) =>
      math.max(0, iv(kandang['umurMinggu']) - 18);
  String statusAfkir(Rec kandang) {
    final u = iv(kandang['umurMinggu']);
    if ('${kandang['status']}' == 'Afkir') return 'Sudah afkir';
    if (u >= 80) return 'Lewat masa produksi, segera afkir';
    if (u >= 72) return 'Siap afkir';
    if (u >= 65) return 'Persiapan afkir';
    return 'Masih produktif';
  }

  bool isAlertRead(Rec a) => readAlertKeys.contains('${a['key']}');
  List<Rec> get unreadAlerts =>
      peringatan().where((a) => !isAlertRead(a)).toList();
  Future<void> _persistReadAlerts() async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList('xf_read_alerts_v1', readAlertKeys.toList());
  }

  void markAlertRead(Rec a) {
    readAlertKeys.add('${a['key']}');
    _persistReadAlerts();
    notifyListeners();
  }

  void markAlertsRead(Iterable<Rec> alerts) {
    readAlertKeys.addAll(alerts.map((a) => '${a['key']}'));
    _persistReadAlerts();
    notifyListeners();
  }

  List<Rec> peringatan() {
    final out = <Rec>[];
    void add(
      String jenis,
      String judul,
      String detail, [
      String tingkat = 'sedang',
      String? key,
    ]) => out.add({
      'key': key ?? '$jenis:$judul:$detail',
      'jenis': jenis,
      'judul': judul,
      'detail': detail,
      'tingkat': tingkat,
    });
    final p = produksiUrut;
    if (p.length >= 2) {
      final lastHdp = hdpOf(p.last);
      final prev = p.sublist(0, p.length - 1);
      final ref = prev.length <= 6 ? prev : prev.sublist(prev.length - 6);
      final avgPrev = ref.fold(0.0, (a, e) => a + hdpOf(e)) / ref.length;
      if (avgPrev - lastHdp >= 5) {
        add(
          'hdp',
          'HDP turun ${dec(avgPrev - lastHdp)} poin',
          'HDP terakhir ${dec(lastHdp)}%, rata-rata sebelumnya ${dec(avgPrev)}%. Periksa pakan, air, cahaya, dan kesehatan ayam.',
          'tinggi',
        );
      }
    }
    if (p.isNotEmpty) {
      final last3 = p.length <= 3 ? p : p.sublist(p.length - 3);
      final mati3 = last3.fold(0.0, (a, e) => a + dv(e['mati']));
      final prevEnd = p.length - last3.length;
      final prev3 = prevEnd <= 0
          ? <Rec>[]
          : p.sublist(math.max(0, prevEnd - 3), prevEnd);
      final matiPrev = prev3.fold(0.0, (a, e) => a + dv(e['mati']));
      if ((mati3 >= 3 && mati3 > matiPrev) || dv(p.last['mati']) >= 5) {
        add(
          'kematian',
          'Kematian ayam naik',
          '${groupNum(mati3)} ekor mati pada ${last3.length} catatan terakhir (sebelumnya ${groupNum(matiPrev)} ekor). Pisahkan ayam sakit dan periksa gejala.',
          'tinggi',
        );
      }
    }
    for (final e in jadwalAkanDatang()) {
      final lewat = '${e['tanggal']}'.compareTo(todayIso()) < 0;
      add(
        'jadwal',
        '${lewat ? 'Jadwal lewat: ' : 'Jadwal dekat: '}${e['nama']}',
        '${e['jenis']} di ${e['kandang']} pada ${dateId('${e['tanggal']}')}.',
        lewat ? 'tinggi' : 'sedang',
      );
    }
    for (final e in stokPakanMenipis) {
      final hari = estimasiHariPakan(e);
      add(
        'stok',
        'Stok pakan ${e['nama']} menipis',
        'Sisa ${groupNum(dv(e['stok']))} ${e['satuan']}${hari.isFinite ? ', perkiraan cukup ${dec(hari)} hari' : ''} (ambang ${groupNum(dv(e['ambangHari']) > 0 ? dv(e['ambangHari']) : 7)} hari).',
        'tinggi',
        'stok:${e['id']}:${e['stok']}',
      );
    }
    for (final e in stokMenipis.where((e) => !pakanMenipis(e))) {
      add(
        'stok',
        'Stok ${e['nama']} menipis',
        'Sisa ${groupNum(dv(e['stok']))} ${e['satuan']} (minimum ${groupNum(dv(e['stokMin']))}).',
        'sedang',
        'stok:${e['id']}:${e['stok']}',
      );
    }
    final batas = isoOf(DateTime.now().add(const Duration(days: 7)));
    for (final e in of('hutang').where(
      (e) =>
          '${e['status']}' != 'Lunas' &&
          '${e['jatuhTempo']}'.isNotEmpty &&
          '${e['jatuhTempo']}'.compareTo(batas) <= 0,
    )) {
      add(
        'hutang',
        '${e['jenis']} ${e['pihak']} jatuh tempo',
        'Sisa ${rp(sisaHutang(e))}, jatuh tempo ${dateId('${e['jatuhTempo']}')}.',
      );
    }
    for (final e in of('kandang')) {
      final st = statusAfkir(e);
      if (st.contains('afkir') &&
          st != 'Sudah afkir' &&
          st != 'Masih produktif') {
        add(
          'afkir',
          '${e['nama']}: $st',
          'Umur ${groupNum(dv(e['umurMinggu']))} minggu, masa produksi ${umurProduksiMinggu(e)} minggu, populasi ${groupNum(dv(e['populasi']))} ekor.',
        );
      }
    }
    return out;
  }

  bool dalamRentang(String? tanggal, String? dari, String? sampai) {
    final t = tanggal ?? '';
    if (dari != null && dari.isNotEmpty && t.compareTo(dari) < 0) return false;
    if (sampai != null && sampai.isNotEmpty && t.compareTo(sampai) > 0)
      return false;
    return true;
  }

  void catatMutasi(Rec barang, String jenis, double jumlah, String keterangan) {
    if (jumlah <= 0) return;
    upsert('stokMutasi', {
      'id': newId(),
      'tanggal': todayIso(),
      'barang': '${barang['nama']}',
      'jenis': jenis,
      'jumlah': jumlah,
      'satuan': '${barang['satuan'] ?? ''}',
      'hargaSatuan': dv(barang['hargaSatuan']),
      'keterangan': keterangan,
    });
  }

  void applyMutasi(Rec mutasi, int sign) {
    for (final g in of('gudang')) {
      if ('${g['nama']}' == '${mutasi['barang']}') {
        final delta =
            ('${mutasi['jenis']}' == 'Masuk' ? 1 : -1) *
            sign *
            dv(mutasi['jumlah']);
        upsert('gudang', {...g, 'stok': math.max(0, dv(g['stok']) + delta)});
        return;
      }
    }
  }

  List<Rec> ringkasanStok({String? dari, String? sampai}) {
    final mutasi = of('stokMutasi')
        .where((e) => dalamRentang('${e['tanggal']}', dari, sampai))
        .toList();
    return [
      for (final g in of('gudang'))
        () {
          final m = mutasi.where((e) => '${e['barang']}' == '${g['nama']}');
          double total(String jenis, bool nilai) => m
              .where((e) => e['jenis'] == jenis)
              .fold(
                0.0,
                (a, e) =>
                    a + dv(e['jumlah']) * (nilai ? dv(e['hargaSatuan']) : 1),
              );
          return <String, dynamic>{
            'nama': g['nama'],
            'kategori': g['kategori'],
            'satuan': g['satuan'],
            'masuk': total('Masuk', false),
            'keluar': total('Keluar', false),
            'nilaiMasuk': total('Masuk', true),
            'nilaiKeluar': total('Keluar', true),
            'sisa': dv(g['stok']),
            'stokMin': dv(g['stokMin']),
            'hargaSatuan': dv(g['hargaSatuan']),
            'nilaiSisa': dv(g['stok']) * dv(g['hargaSatuan']),
          };
        }(),
    ];
  }

  Map<String, double> ringkasanJurnal({String? dari, String? sampai}) {
    final semua = of('jurnal');
    final periode = semua.where(
      (e) => dalamRentang('${e['tanggal']}', dari, sampai),
    );
    double total(Iterable<Rec> list, String tipe) => list
        .where((e) => e['tipe'] == tipe)
        .fold(0.0, (a, e) => a + dv(e['jumlah']));
    final masuk = total(periode, 'Pemasukan');
    final keluar = total(periode, 'Pengeluaran');
    final sebelum = (dari == null || dari.isEmpty)
        ? <Rec>[]
        : semua.where((e) => '${e['tanggal']}'.compareTo(dari) < 0);
    final saldoAwal =
        total(sebelum, 'Pemasukan') - total(sebelum, 'Pengeluaran');
    return {
      'pemasukan': masuk,
      'pengeluaran': keluar,
      'labaRugi': masuk - keluar,
      'arusKasMasuk': masuk,
      'arusKasKeluar': keluar,
      'arusKasNeto': masuk - keluar,
      'saldoAwal': saldoAwal,
      'saldoAkhir': saldoAwal + masuk - keluar,
    };
  }

  String exportBackup() => const JsonEncoder.withIndent('  ').convert({
    'app': 'XeraFarm',
    'versi': '1.3.1',
    'dieksporPada': DateTime.now().toIso8601String(),
    'catatan': 'Berkas cadangan lokal. Simpan di penyimpanan awan pilihan Anda sendiri; XeraFarm belum punya server awan.',
    'db': db.toJson(),
  });
  String? restoreBackup(String text) {
    try {
      final j = jsonDecode(text);
      if (j is! Map) return 'Berkas bukan cadangan XeraFarm yang valid.';
      final raw = j['db'] is Map
          ? Map<String, dynamic>.from(j['db'] as Map)
          : Map<String, dynamic>.from(j);
      final parsed = Db.fromJson(raw);
      if (parsed.farms.isEmpty) return 'Cadangan tidak berisi peternakan.';
      db = parsed;
      save();
      return null;
    } catch (_) {
      return 'Berkas JSON tidak bisa dibaca. Periksa isi berkas cadangan.';
    }
  }
}

double totalJual(Rec e) => dv(e['qty']) * dv(e['harga']) - dv(e['diskon']);

// ---------- Liquid Glass ----------
/// Latar Liquid Glass: gradien hijau-biru dengan blob warna yang
/// diburamkan BackdropFilter; permukaan di atasnya transparan.
class LiquidGlassBackground extends StatelessWidget {
  const LiquidGlassBackground({
    super.key,
    required this.child,
    this.dark = false,
  });
  final Widget child;
  final bool dark;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [
                      Color(0xFF0B2E2A),
                      Color(0xFF0F2846),
                      Color(0xFF123B2A),
                    ]
                  : const [
                      Color(0xFFD8F3E3),
                      Color(0xFFD6ECFF),
                      Color(0xFFFFF3D6),
                    ],
            ),
          ),
        ),
      ),
      Positioned(
        top: -70,
        right: -50,
        child: Container(
          width: 240,
          height: 240,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFF20B37C),
          ),
        ),
      ),
      Positioned(
        top: 260,
        left: -90,
        child: Container(
          width: 260,
          height: 260,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFF4AA8E0),
          ),
        ),
      ),
      Positioned(
        bottom: -80,
        right: 30,
        child: Container(
          width: 220,
          height: 220,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFFE8A020),
          ),
        ),
      ),
      Positioned.fill(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 42, sigmaY: 42),
          child: ColoredBox(
            color: (dark ? Colors.black : Colors.white).withValues(alpha: 0.18),
          ),
        ),
      ),
      child,
    ],
  );
}

// ---------- app ----------
class XeraFarmApp extends StatefulWidget {
  const XeraFarmApp({super.key});
  @override
  State<XeraFarmApp> createState() => _XeraFarmAppState();
}

class _XeraFarmAppState extends State<XeraFarmApp> {
  final store = Store();
  @override
  void initState() {
    super.initState();
    store.addListener(_rebuild);
    store.load();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    store.removeListener(_rebuild);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: kGreen,
      primary: kGreen,
      secondary: kYellow,
    );
    final liquid = store.themeStyle == 'liquid';
    return AnimatedBuilder(
      animation: store,
      builder: (_, _) => MaterialApp(
        builder: (context, child) => liquid
            ? LiquidGlassBackground(
                dark: store.darkMode,
                child: child ?? const SizedBox(),
              )
            : child ?? const SizedBox(),
        title: 'XeraFarm',
        locale: Locale(store.lang == 'en' ? 'en' : 'id'),
        supportedLocales: const [Locale('id'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        debugShowCheckedModeBanner: false,
        themeMode: store.darkMode ? ThemeMode.dark : ThemeMode.light,
        darkTheme: ThemeData(
          fontFamily: 'Roboto',
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: kGreen,
            brightness: Brightness.dark,
            primary: kLogoGreen,
            secondary: kYellow,
          ),
          scaffoldBackgroundColor: liquid
              ? Colors.transparent
              : const Color(0xFF101613),
          dialogTheme: DialogThemeData(
            backgroundColor: liquid
                ? Colors.white.withValues(alpha: 0.88)
                : null,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(liquid ? 24 : 16),
            ),
          ),
          appBarTheme: AppBarTheme(
            backgroundColor: liquid
                ? kGreenDark.withValues(alpha: 0.72)
                : kGreenDark,
            foregroundColor: Colors.white,
            elevation: 0,
            titleTextStyle: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          // Kartu tetap terang supaya teks lama yang berwarna gelap terbaca.
          cardTheme: CardThemeData(
            color: liquid
                ? Colors.white.withValues(alpha: 0.62)
                : const Color(0xFFF7FAF5),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(liquid ? 20 : 16),
              side: BorderSide(
                color: Colors.white.withValues(alpha: liquid ? 0.65 : 0),
              ),
            ),
            margin: EdgeInsets.zero,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            labelStyle: const TextStyle(color: kMuted),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: kGreen.withValues(alpha: 0.35)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: kLogoGreen, width: 1.6),
            ),
          ),
          textTheme: const TextTheme(
            bodyMedium: TextStyle(color: kInk),
            bodyLarge: TextStyle(color: kInk),
            titleMedium: TextStyle(color: kInk),
            titleLarge: TextStyle(color: kInk),
          ),
          listTileTheme: const ListTileThemeData(
            textColor: kInk,
            iconColor: kGreen,
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: kGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            backgroundColor: kYellow,
            foregroundColor: kInk,
          ),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: liquid
                ? const Color(0xFF16211A).withValues(alpha: 0.72)
                : const Color(0xFF16211A),
            indicatorColor: kYellow.withValues(alpha: 0.35),
            iconTheme: WidgetStateProperty.all(
              const IconThemeData(color: Colors.white),
            ),
            labelTextStyle: WidgetStateProperty.all(
              const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ),
        theme: ThemeData(
          fontFamily: 'Roboto',
          useMaterial3: true,
          colorScheme: scheme,
          scaffoldBackgroundColor: liquid ? Colors.transparent : kBg,
          dialogTheme: DialogThemeData(
            backgroundColor: liquid
                ? Colors.white.withValues(alpha: 0.82)
                : null,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(liquid ? 24 : 16),
            ),
          ),
          appBarTheme: AppBarTheme(
            backgroundColor: liquid ? kGreen.withValues(alpha: 0.78) : kGreen,
            foregroundColor: Colors.white,
            elevation: 0,
            titleTextStyle: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          cardTheme: CardThemeData(
            color: liquid ? Colors.white.withValues(alpha: 0.55) : Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(liquid ? 20 : 16),
              side: BorderSide(
                color: liquid
                    ? Colors.white.withValues(alpha: 0.7)
                    : kGreen.withValues(alpha: 0.10),
              ),
            ),
            margin: EdgeInsets.zero,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: kGreen.withValues(alpha: 0.25)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: kGreen, width: 1.6),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: kGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            backgroundColor: kYellow,
            foregroundColor: kInk,
          ),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: liquid
                ? Colors.white.withValues(alpha: 0.65)
                : Colors.white,
            indicatorColor: kYellow.withValues(alpha: 0.35),
            labelTextStyle: WidgetStateProperty.all(
              const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: kInk,
              ),
            ),
          ),
        ),
        home: store.loaded
            ? (store.loggedIn ? Shell(store: store) : AuthPage(store: store))
            : const SplashPage(),
      ),
    );
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.store});
  final Store store;
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  bool registerMode = false;
  bool obscure = true;
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  final farm = TextEditingController();
  final invite = TextEditingController();
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    confirm.dispose();
    farm.dispose();
    invite.dispose();
    super.dispose();
  }

  String? req(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? '$label wajib diisi' : null;
  String? emailVal(String? v) {
    final e = v?.trim() ?? '';
    if (e.isEmpty) return 'Email wajib diisi';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e))
      return 'Format email belum benar';
    return null;
  }

  void submit() {
    if (!form.currentState!.validate()) return;
    final err = registerMode
        ? widget.store.register(
            name: name.text,
            email: email.text,
            password: password.text,
            farmName: farm.text,
            inviteCode: invite.text,
          )
        : widget.store.login(
            email.text,
            password.text,
            inviteCode: invite.text,
          );
    if (err != null && mounted) snack(context, err);
  }

  Future<void> forgot() async {
    final e = TextEditingController(text: email.text);
    final pw = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const XText('Lupa kata sandi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const XText(
              'Akun XeraFarm tersimpan lokal di perangkat ini, jadi reset dilakukan langsung di sini tanpa email.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: e,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: tx('Email terdaftar')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pw,
              obscureText: true,
              decoration: InputDecoration(
                labelText: tx('Kata sandi baru (min. 6 karakter)'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const XText('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const XText('Reset'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (pw.text.length < 6) {
      snack(context, 'Kata sandi baru minimal 6 karakter.');
      return;
    }
    final err = widget.store.resetPassword(e.text, pw.text);
    snack(context, err ?? 'Kata sandi berhasil direset. Silakan masuk.');
  }

  Widget field(
    TextEditingController c,
    String label,
    IconData icon, {
    TextInputType? type,
    bool secret = false,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: c,
      keyboardType: type,
      obscureText: secret && obscure,
      validator: validator,
      decoration: InputDecoration(
        labelText: tx(label),
        filled: true,
        fillColor: Colors.white,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: kNavy.withValues(alpha: 0.18)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: kLogoGreen, width: 1.6),
        ),
        prefixIcon: Icon(icon, color: kNavy),
        suffixIcon: secret
            ? IconButton(
                icon: Icon(
                  obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => obscure = !obscure),
              )
            : null,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/logo-full-small.png',
                    width: 230,
                    height: 213,
                    fit: BoxFit.contain,
                    errorBuilder: (c, e, s) => const XText(
                      'XeraFarm',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        color: kNavy,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const XText(
                  'Kelola peternakan ayam petelur, rapi dari genggaman.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kMuted, height: 1.4),
                ),
                const SizedBox(height: 24),
                SegmentedButton<bool>(
                  style: SegmentedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: kNavy,
                    selectedBackgroundColor: kLogoGreen.withValues(alpha: 0.16),
                    selectedForegroundColor: kNavy,
                    side: BorderSide(color: kNavy.withValues(alpha: 0.22)),
                  ),
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: XText('Masuk'),
                      icon: Icon(Icons.login),
                    ),
                    ButtonSegment(
                      value: true,
                      label: XText('Daftar'),
                      icon: Icon(Icons.person_add_alt),
                    ),
                  ],
                  selected: {registerMode},
                  onSelectionChanged: (v) =>
                      setState(() => registerMode = v.first),
                ),
                const SizedBox(height: 20),
                XText(
                  registerMode
                      ? 'Buat akun peternakan'
                      : 'Selamat datang kembali',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: kNavy,
                  ),
                ),
                XText(
                  registerMode
                      ? 'Daftar sekali, sesi tersimpan di perangkat ini.'
                      : 'Masuk untuk melanjutkan pencatatan.',
                  style: const TextStyle(color: kMuted),
                ),
                const SizedBox(height: 18),
                Form(
                  key: form,
                  child: Column(
                    children: [
                      if (registerMode)
                        field(
                          name,
                          'Nama lengkap',
                          Icons.person_outline,
                          validator: (v) => req(v, 'Nama'),
                        ),
                      field(
                        email,
                        'Email',
                        Icons.mail_outline,
                        type: TextInputType.emailAddress,
                        validator: emailVal,
                      ),
                      if (registerMode)
                        field(
                          farm,
                          'Nama peternakan',
                          Icons.home_work_outlined,
                          validator: (v) => invite.text.trim().isNotEmpty
                              ? null
                              : req(v, 'Nama peternakan'),
                        ),
                      field(
                        password,
                        'Kata sandi',
                        Icons.lock_outline,
                        secret: true,
                        validator: (v) => (v == null || v.length < 6)
                            ? 'Minimal 6 karakter'
                            : null,
                      ),
                      if (registerMode)
                        field(
                          confirm,
                          'Ulangi kata sandi',
                          Icons.lock_outline,
                          secret: true,
                          validator: (v) => v != password.text
                              ? 'Kata sandi tidak sama'
                              : null,
                        ),
                      field(
                        invite,
                        'Kode undangan karyawan (boleh kosong)',
                        Icons.group_add_outlined,
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: kNavy,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: submit,
                  child: XText(registerMode ? 'Daftar dan mulai' : 'Masuk'),
                ),
                if (!registerMode)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: kLogoGreen),
                    onPressed: forgot,
                    child: const XText('Lupa kata sandi?'),
                  ),
                const SizedBox(height: 8),
                const XText(
                  'Akun dan data tersimpan offline di perangkat ini. '
                  'Karyawan yang diundang: daftar memakai email undangan '
                  'dan masukkan kode undangannya.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kMuted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.store});
  final Store store;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    // Tab sama tampilannya, Jurnal hanya untuk Pemilik/Admin.
    final tabs = <(String, IconData, IconData, Widget)>[
      (
        tr('Beranda', 'Home'),
        Icons.home_outlined,
        Icons.home,
        HomePage(store: s, goTab: (i) => setState(() => tab = i)),
      ),
      (
        tr('Operasional', 'Operations'),
        Icons.agriculture_outlined,
        Icons.agriculture,
        OperasionalPage(store: s),
      ),
      (
        tr('Gudang', 'Warehouse'),
        Icons.warehouse_outlined,
        Icons.warehouse,
        GudangPage(store: s),
      ),
      if (s.can('jurnal'))
        (
          tr('Jurnal', 'Journal'),
          Icons.menu_book_outlined,
          Icons.menu_book,
          JurnalPage(store: s),
        ),
      (
        tr('Akun', 'Account'),
        Icons.person_outline,
        Icons.person,
        AkunPage(store: s),
      ),
    ];
    if (tab >= tabs.length) tab = tabs.length - 1;
    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(index: tab, children: [for (final t in tabs) t.$4]),
          if (tab == 0 && s.can('ai'))
            Positioned(right: 14, bottom: 14, child: AiFab(store: s)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          for (final t in tabs)
            NavigationDestination(
              icon: Icon(t.$2),
              selectedIcon: Icon(t.$3),
              label: t.$1,
            ),
        ],
      ),
    );
  }
}

void pushPage(BuildContext c, Store s, Widget Function() pageBuilder) {
  Navigator.of(c).push(
    MaterialPageRoute(
      builder: (_) =>
          AnimatedBuilder(animation: s, builder: (_, _) => pageBuilder()),
    ),
  );
}

class AiFab extends StatelessWidget {
  const AiFab({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
    heroTag: 'tanya-ai-fab',
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.88,
        child: AiPage(store: store, embedded: true),
      ),
    ),
    backgroundColor: kNavy,
    foregroundColor: Colors.white,
    elevation: 3,
    extendedPadding: const EdgeInsets.symmetric(horizontal: 14),
    extendedIconLabelSpacing: 6,
    shape: const StadiumBorder(side: BorderSide(color: kLogoGreen, width: 1.2)),
    icon: const Icon(Icons.auto_awesome, size: 18, color: kLogoGreen),
    label: const XText(
      'Tanya AI',
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
    ),
  );
}

// ---------- widget bersama ----------
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action});
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
    child: Row(
      children: [
        Expanded(
          child: XText(
            text,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white
                  : kInk,
            ),
          ),
        ),
        ?action,
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      child: Column(
        children: [
          Icon(icon, size: 44, color: kGreen.withValues(alpha: 0.45)),
          const SizedBox(height: 10),
          XText(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMuted),
          ),
        ],
      ),
    ),
  );
}

class ChipTag extends StatelessWidget {
  const ChipTag(this.text, {super.key, this.color = kGreen});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(99),
    ),
    child: XText(
      text,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    ),
  );
}

Future<bool> confirmDelete(BuildContext c, String what) async {
  final ok = await showDialog<bool>(
    context: c,
    builder: (dialogContext) => AlertDialog(
      title: const XText('Hapus data?'),
      content: XText('$what akan dihapus permanen dari perangkat ini.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const XText('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kRed),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const XText('Hapus'),
        ),
      ],
    ),
  );
  return ok ?? false;
}

class F {
  const F(
    this.key,
    this.label, {
    this.type = 'text',
    this.options = const [],
    this.hint,
  });
  final String key;
  final String label;
  final String type; // text | num | date | select
  final List<String> options;
  final String? hint;
}

/// Form generik. Mengembalikan map string, atau null bila batal.
Future<Map<String, String>?> showForm(
  BuildContext c, {
  required String title,
  required List<F> fields,
  Map<String, String> initial = const {},
}) {
  final ctrls = {
    for (final f in fields)
      f.key: TextEditingController(text: initial[f.key] ?? ''),
  };
  final selects = <String, String?>{
    for (final f in fields.where((e) => e.type == 'select'))
      f.key: f.options.contains(initial[f.key])
          ? initial[f.key]
          : (f.options.isEmpty ? null : f.options.first),
  };
  final formKey = GlobalKey<FormState>();
  return showModalBottomSheet<Map<String, String>>(
    context: c,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.of(ctx).viewInsets.bottom + 20,
      ),
      child: Form(
        key: formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              XText(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: kInk,
                ),
              ),
              const SizedBox(height: 16),
              for (final f in fields) ...[
                if (f.type == 'select')
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: selects[f.key],
                    decoration: InputDecoration(labelText: tx(f.label)),
                    items: f.options
                        .map((o) => DropdownMenuItem(value: o, child: XText(o)))
                        .toList(),
                    onChanged: (v) => selects[f.key] = v,
                  )
                else
                  TextFormField(
                    controller: ctrls[f.key],
                    keyboardType: f.type == 'num'
                        ? const TextInputType.numberWithOptions(decimal: true)
                        : TextInputType.text,
                    decoration: InputDecoration(
                      labelText: tx(f.label),
                      hintText: f.hint == null ? null : tx(f.hint!),
                      suffixIcon: f.type == 'date'
                          ? IconButton(
                              icon: const Icon(Icons.calendar_month_outlined),
                              onPressed: () async {
                                final cur =
                                    DateTime.tryParse(ctrls[f.key]!.text) ??
                                    DateTime.now();
                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate: cur,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) {
                                  ctrls[f.key]!.text = isoOf(picked);
                                }
                              },
                            )
                          : null,
                    ),
                    validator: (v) {
                      if (const {
                        'catatan',
                        'supplier',
                        'dosis',
                        'ambangHari',
                        'telepon',
                        'jamPulang',
                        'pembeli',
                        'keterangan',
                      }.contains(f.key)) {
                        return null;
                      }
                      if (v == null || v.trim().isEmpty) return 'Wajib diisi';
                      if (f.type == 'num' &&
                          double.tryParse(v.replaceAll(',', '.')) == null) {
                        return 'Harus angka';
                      }
                      if (f.type == 'date' &&
                          DateTime.tryParse(v.trim()) == null) {
                        return 'Format tanggal YYYY-MM-DD';
                      }
                      return null;
                    },
                  ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const XText('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        if (!formKey.currentState!.validate()) return;
                        Navigator.pop(ctx, {
                          for (final f in fields)
                            f.key: f.type == 'select'
                                ? (selects[f.key] ?? '')
                                : ctrls[f.key]!.text.trim(),
                        });
                      },
                      child: const XText('Simpan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Rec recFrom(Map<String, String> v, List<String> numKeys, {String? id}) {
  final out = <String, dynamic>{'id': id ?? newId()};
  v.forEach((k, val) => out[k] = numKeys.contains(k) ? dv(val) : val);
  return out;
}

Map<String, String> initFrom(
  Rec? r,
  List<F> fields, [
  Map<String, String> dflt = const {},
]) => {
  for (final f in fields)
    f.key: r == null ? (dflt[f.key] ?? '') : '${r[f.key] ?? ''}',
};

Widget recordActions(
  BuildContext c, {
  required VoidCallback onEdit,
  required VoidCallback onDelete,
}) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    IconButton(
      tooltip: tx('Ubah'),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 38, height: 38),
      icon: const Icon(Icons.edit_outlined, color: kGreen),
      onPressed: onEdit,
    ),
    IconButton(
      tooltip: tx('Hapus'),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 38, height: 38),
      icon: const Icon(Icons.delete_outline, color: kRed),
      onPressed: onDelete,
    ),
  ],
);

// ---------- Beranda ----------
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.store, required this.goTab});
  final Store store;
  final void Function(int) goTab;

  @override
  Widget build(BuildContext context) {
    final s = store;
    final last = s.produksiTerakhir;
    final allMenus = <(String, IconData, String, VoidCallback)>[
      (
        'kandang',
        Icons.home_work_outlined,
        tr('Kandang', 'Coops'),
        () => pushPage(context, s, () => KandangPage(store: s)),
      ),
      (
        'produksi',
        Icons.egg_outlined,
        tr('Produksi', 'Production'),
        () => pushPage(context, s, () => ProduksiPage(store: s)),
      ),
      (
        'kesehatan',
        Icons.health_and_safety_outlined,
        tr('Kesehatan', 'Health'),
        () => pushPage(context, s, () => KesehatanPage(store: s)),
      ),
      (
        'jadwal',
        Icons.event_note_outlined,
        tr('Jadwal', 'Schedule'),
        () => pushPage(context, s, () => JadwalPage(store: s)),
      ),
      (
        'hargaTelur',
        Icons.price_change_outlined,
        tr('Harga Telur', 'Egg Price'),
        () => pushPage(context, s, () => HargaTelurPage(store: s)),
      ),
      (
        'gudang',
        Icons.warehouse_outlined,
        tr('Gudang', 'Warehouse'),
        () => goTab(2),
      ),
      (
        'pos',
        Icons.point_of_sale_outlined,
        tr('Penjualan', 'Sales (POS)'),
        () => pushPage(context, s, () => PenjualanPage(store: s)),
      ),
      (
        'hutang',
        Icons.account_balance_wallet_outlined,
        tr('Hutang Piutang', 'Debt & Receivables'),
        () => pushPage(context, s, () => HutangPage(store: s)),
      ),
      (
        'karyawan',
        Icons.badge_outlined,
        tr('Karyawan', 'Employees'),
        () => pushPage(context, s, () => KaryawanPage(store: s)),
      ),
      (
        'afkir',
        Icons.swap_horiz_outlined,
        'Afkir',
        () => pushPage(context, s, () => AfkirPage(store: s)),
      ),
      (
        'kalkulator',
        Icons.calculate_outlined,
        tr('Kalkulator', 'Calculator'),
        () => pushPage(context, s, () => KalkulatorPage(store: s)),
      ),
      (
        'mutasi',
        Icons.swap_vert_outlined,
        tr('Mutasi Stok', 'Stock Movement'),
        () => pushPage(context, s, () => MutasiStokPage(store: s)),
      ),
      (
        'laporan',
        Icons.bar_chart_outlined,
        tr('Laporan', 'Reports'),
        () => pushPage(context, s, () => LaporanPage(store: s)),
      ),
      (
        'denah',
        Icons.map_outlined,
        tr('Denah Kandang', 'Farm Map'),
        () => pushPage(context, s, () => DenahPage(store: s)),
      ),
      (
        'qris',
        Icons.qr_code_2_outlined,
        'QRIS',
        () => pushPage(context, s, () => QrisPage(store: s)),
      ),
    ];
    final menus = allMenus.where((m) => s.can(m.$1)).toList();
    final alerts = s.unreadAlerts.where((a) {
      final j = '${a['jenis']}';
      if (s.effectiveRole == 'kasir') return j == 'stok';
      if (s.effectiveRole == 'kandang') return j != 'hutang';
      return true;
    }).toList();
    final unread = alerts.length;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [kGreenDark, kGreen],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 52, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Image.asset(
                    'assets/logo-mark-light.png',
                    width: 46,
                    height: 46,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: XText(
                      'XeraFarm',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: tx('Peringatan'),
                    onPressed: () =>
                        pushPage(context, s, () => PeringatanPage(store: s)),
                    icon: Badge(
                      isLabelVisible: unread > 0,
                      label: XText('$unread'),
                      backgroundColor: kRed,
                      child: const Icon(
                        Icons.notifications_outlined,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => goTab(4),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: ProfileAvatar(store: s, radius: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              XText(
                '${s.db.farm['nama']}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              XText(
                '${s.db.farm['lokasi']}  •  ${todayLong()}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  RoleBadge(s.effectiveRole, onDark: true),
                  const SizedBox(width: 8),
                  Flexible(
                    child: XText(
                      '${s.user?['name'] ?? ''}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.50,
                children: [
                  if (s.effectiveRole != 'kasir')
                    _kpi(
                      Icons.pets_outlined,
                      tr('Populasi ayam', 'Chicken population'),
                      '${groupNum(s.populasi)} ekor',
                      tr(
                        '${s.of('kandang').length} kandang aktif',
                        '${s.of('kandang').length} active coops',
                      ),
                    ),
                  if (s.effectiveRole != 'kasir')
                    _kpi(
                      Icons.egg_outlined,
                      tr('Produksi terakhir', 'Latest production'),
                      last == null
                          ? '-'
                          : '${groupNum(dv(last['telurButir']))} butir',
                      last == null
                          ? 'Belum ada data'
                          : '${dec(dv(last['telurKg']))} kg • ${dateId('${last['tanggal']}')}',
                    ),
                  if (s.effectiveRole != 'kasir')
                    _kpi(
                      Icons.trending_up,
                      tr('HDP terakhir', 'Latest HDP'),
                      '${dec(s.hdpOf(last))}%',
                      'FCR ${dec(s.fcrOf(last), 2)}',
                    ),
                  if (s.effectiveRole != 'kandang')
                    _kpi(
                      Icons.payments_outlined,
                      tr('Penjualan hari ini', 'Sales today'),
                      rp(s.penjualanHariIni()),
                      s.can('jurnal')
                          ? '${tr('Saldo jurnal', 'Journal balance')} ${rp(s.jurnalTotal('Pemasukan') - s.jurnalTotal('Pengeluaran'))}'
                          : tr('Transaksi POS hari ini', 'POS sales today'),
                    ),
                  if (s.effectiveRole == 'kasir')
                    _kpi(
                      Icons.warehouse_outlined,
                      tr('Stok menipis', 'Low stock'),
                      '${s.stokMenipis.length} ${tr('barang', 'items')}',
                      tr('Lihat di menu Gudang', 'See Warehouse menu'),
                    ),
                ],
              ),
              SectionTitle(tr('Menu utama', 'Main menu')),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.80,
                children: [
                  for (final m in menus)
                    Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: m.$4,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: kGreen.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(m.$2, color: kGreen, size: 25),
                            ),
                            const SizedBox(height: 7),
                            XText(
                              m.$3,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: kInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              SectionTitle(
                tr('Perlu perhatian', 'Needs attention'),
                action: TextButton(
                  onPressed: () =>
                      pushPage(context, s, () => PeringatanPage(store: s)),
                  child: const XText('Lihat semua'),
                ),
              ),
              if (alerts.isEmpty)
                const EmptyState(
                  icon: Icons.check_circle_outline,
                  text: 'Semua aman. Tidak ada peringatan saat ini.',
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (final a in alerts.take(5))
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                (a['tingkat'] == 'tinggi' ? kRed : kYellow)
                                    .withValues(alpha: 0.16),
                            child: Icon(
                              alertIcon('${a['jenis']}'),
                              color: a['tingkat'] == 'tinggi'
                                  ? kRed
                                  : const Color(0xFF9A6700),
                              size: 20,
                            ),
                          ),
                          title: XText(
                            '${a['judul']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: kInk,
                            ),
                          ),
                          subtitle: XText('${a['detail']}'),
                          trailing: TextButton(
                            onPressed: () => s.markAlertRead(a),
                            child: const XText('Tandai dibaca'),
                          ),
                          onTap: () => openAlert(context, s, '${a['jenis']}'),
                        ),
                    ],
                  ),
                ),
              if (s.effectiveRole != 'kasir')
                SectionTitle(
                  tr(
                    'Produksi 7 catatan terakhir',
                    'Last 7 production records',
                  ),
                ),
              if (s.effectiveRole != 'kasir')
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: s.produksiUrut.isEmpty
                        ? const XText(
                            'Belum ada catatan produksi.',
                            style: TextStyle(color: kMuted),
                          )
                        : BarRows(
                            labels: s.produksiUrut.reversed
                                .take(7)
                                .toList()
                                .reversed
                                .map(
                                  (e) =>
                                      '${DateTime.tryParse('${e['tanggal']}')?.day ?? ''}',
                                )
                                .toList(),
                            values: s.produksiUrut.reversed
                                .take(7)
                                .toList()
                                .reversed
                                .map((e) => dv(e['telurButir']))
                                .toList(),
                            suffix: 'butir',
                          ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kpi(IconData icon, String label, String value, String sub) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: kGreen, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: XText(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: kMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          XText(
            value,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: kInk,
            ),
          ),
          const SizedBox(height: 2),
          XText(
            sub,
            style: const TextStyle(fontSize: 11.5, color: kMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ),
  );
}

class BarRows extends StatelessWidget {
  const BarRows({
    super.key,
    required this.labels,
    required this.values,
    this.suffix = '',
  });
  final List<String> labels;
  final List<double> values;
  final String suffix;
  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return const XText('Belum ada data.', style: TextStyle(color: kMuted));
    }
    final maxV = values.reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: 172,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  XText(
                    groupNum(values[i]),
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: kGreenDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 26,
                    height: maxV == 0 ? 4 : 8 + (values[i] / maxV) * 78,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [kYellow, kGreen],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  const SizedBox(height: 6),
                  XText(
                    labels[i],
                    style: const TextStyle(fontSize: 11, color: kMuted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ---------- Operasional ----------
class OperasionalPage extends StatelessWidget {
  const OperasionalPage({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) {
    final s = store;
    final allItems = <(String, IconData, String, String, Widget Function())>[
      (
        'kandang',
        Icons.home_work_outlined,
        tr('Kandang', 'Coops'),
        '${s.of('kandang').length} kandang • ${groupNum(s.populasi)} ekor',
        () => KandangPage(store: s),
      ),
      (
        'produksi',
        Icons.egg_outlined,
        tr('Produksi harian', 'Daily production'),
        'Catat telur, pakan, HDP, dan FCR',
        () => ProduksiPage(store: s),
      ),
      (
        'kesehatan',
        Icons.health_and_safety_outlined,
        tr('Kesehatan', 'Health'),
        'Vaksin, obat, vitamin, pemeriksaan',
        () => KesehatanPage(store: s),
      ),
      (
        'pos',
        Icons.point_of_sale_outlined,
        tr('Penjualan (POS)', 'Sales (POS)'),
        'Transaksi telur dan produk lain',
        () => PenjualanPage(store: s),
      ),
      (
        'jadwal',
        Icons.event_note_outlined,
        tr('Jadwal vaksin & obat', 'Vaccine & medicine schedule'),
        '${s.jadwalAkanDatang().length} pengingat dalam 7 hari',
        () => JadwalPage(store: s),
      ),
      (
        'hargaTelur',
        Icons.price_change_outlined,
        tr('Harga telur harian', 'Daily egg price'),
        s.hargaTelurTerbaru == null
            ? 'Catat harga telur hari ini'
            : 'Terbaru ${rp(dv(s.hargaTelurTerbaru!['hargaPerKg']))}/kg',
        () => HargaTelurPage(store: s),
      ),
      (
        'hutang',
        Icons.account_balance_wallet_outlined,
        tr('Hutang piutang', 'Debt & receivables'),
        'Piutang ${rp(s.totalBelumLunas('Piutang'))} - hutang ${rp(s.totalBelumLunas('Hutang'))}',
        () => HutangPage(store: s),
      ),
      (
        'karyawan',
        Icons.badge_outlined,
        tr('Karyawan, absensi & tugas', 'Employees, attendance & tasks'),
        '${s.of('karyawan').length} karyawan - ${s.of('tugas').where((e) => e['status'] != 'Selesai').length} tugas belum selesai',
        () => KaryawanPage(store: s),
      ),
      (
        'afkir',
        Icons.swap_horiz_outlined,
        tr('Afkir & umur produksi', 'Culling & laying age'),
        'Masa produksi dan kesiapan afkir per kandang',
        () => AfkirPage(store: s),
      ),
      (
        'kalkulator',
        Icons.calculate_outlined,
        tr('Kalkulator untung rugi', 'Profit calculator'),
        'Perkiraan laba, BEP, dan margin harian',
        () => KalkulatorPage(store: s),
      ),
      (
        'peringatan',
        Icons.notifications_outlined,
        tr('Peringatan', 'Alerts'),
        s.unreadAlerts.isEmpty
            ? 'Tidak ada peringatan belum dibaca'
            : '${s.unreadAlerts.length} peringatan belum dibaca',
        () => PeringatanPage(store: s),
      ),
      (
        'ekspor',
        Icons.ios_share_outlined,
        tr('Ekspor & cadangan', 'Export & backup'),
        'Excel, CSV, PDF, dan cadangan JSON',
        () => EksporPage(store: s),
      ),
      (
        'mutasi',
        Icons.swap_vert_outlined,
        tr('Mutasi stok gudang', 'Stock movement'),
        'Stok masuk, keluar, sisa, dan nilai stok',
        () => MutasiStokPage(store: s),
      ),
      (
        'laporan',
        Icons.bar_chart_outlined,
        tr('Laporan lengkap', 'Full reports'),
        'Filter tanggal, gudang, jurnal, arus kas, ekspor',
        () => LaporanPage(store: s),
      ),
      (
        'denah',
        Icons.map_outlined,
        tr('Denah kandang', 'Farm map'),
        'Geser posisi kandang sesuai lahan',
        () => DenahPage(store: s),
      ),
      (
        'qris',
        Icons.qr_code_2_outlined,
        'QRIS pembayaran',
        'Tampilkan QRIS pemilik ke pembeli',
        () => QrisPage(store: s),
      ),
      (
        'invite',
        Icons.group_add_outlined,
        tr('Anggota & undangan', 'Members & invites'),
        'Undang Admin, Kasir, Karyawan Kandang',
        () => MembersPage(store: s),
      ),
      (
        'sync',
        Icons.cloud_sync_outlined,
        tr('Sinkron Supabase', 'Supabase sync'),
        s.lastSyncAt == null
            ? 'Belum pernah sinkron'
            : 'Terakhir sinkron ${s.lastSyncAt}',
        () => SyncPage(store: s),
      ),
      (
        'langganan',
        Icons.workspace_premium_outlined,
        tr('Langganan Bisnis', 'Business subscription'),
        s.subscriptionStatus,
        () => SubscriptionPage(store: s),
      ),
      (
        'notifikasi',
        Icons.notifications_active_outlined,
        tr('Notifikasi pengingat', 'Reminder notifications'),
        'Jadwal vaksin dan stok menipis di HP ini',
        () => NotificationsPage(store: s),
      ),
    ];
    final items = allItems.where((it) => s.can(it.$1)).toList();
    return Scaffold(
      appBar: AppBar(title: XText(tr('Operasional', 'Operations'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final it in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: kGreen.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(it.$2, color: kGreen, size: 27),
                  ),
                  title: XText(
                    it.$3,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: kInk,
                    ),
                  ),
                  subtitle: XText(it.$4),
                  trailing: const Icon(Icons.chevron_right, color: kMuted),
                  onTap: () => pushPage(context, s, it.$5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------- Kandang ----------
class KandangPage extends StatelessWidget {
  const KandangPage({super.key, required this.store});
  final Store store;
  static const fields = [
    F('nama', 'Nama kandang'),
    F(
      'tipe',
      'Tipe kandang',
      type: 'select',
      options: ['Baterai', 'Litter', 'Umbaran', 'Closed house'],
    ),
    F('kapasitas', 'Kapasitas (ekor)', type: 'num'),
    F('populasi', 'Populasi saat ini (ekor)', type: 'num'),
    F('umurMinggu', 'Umur ayam (minggu)', type: 'num'),
    F(
      'status',
      'Status',
      type: 'select',
      options: ['Produksi', 'Grower', 'Pullet', 'Afkir', 'Kosong'],
    ),
    F('tanggalMasuk', 'Tanggal masuk', type: 'date'),
  ];
  static const numKeys = ['kapasitas', 'populasi', 'umurMinggu'];

  Future<void> edit(BuildContext c, [Rec? r]) async {
    final v = await showForm(
      c,
      title: r == null ? 'Tambah kandang' : 'Ubah kandang',
      fields: fields,
      initial: initFrom(r, fields, {'tanggalMasuk': todayIso()}),
    );
    if (v == null || !c.mounted) return;
    final rec = recFrom(v, numKeys, id: r?['id'] as String?);
    // Penanda denah (lat/lng) tidak ada di formulir: pertahankan.
    for (final k in const [
      'lat',
      'lng',
      'denahX',
      'denahY',
      'lokasiTerkunci',
    ]) {
      if (r != null && r[k] != null) rec[k] = r[k];
    }
    store.upsert('kandang', rec);
    snack(c, 'Kandang tersimpan.');
  }

  @override
  Widget build(BuildContext context) {
    final list = store.of('kandang');
    return Scaffold(
      appBar: AppBar(title: const XText('Kandang')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => edit(context),
        icon: const Icon(Icons.add),
        label: const XText('Kandang'),
      ),
      body: list.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: EmptyState(
                icon: Icons.home_work_outlined,
                text: 'Belum ada kandang. Tambahkan kandang pertama Anda.',
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (c, i) {
                final e = list[i];
                final cap = dv(e['kapasitas']);
                final ratio = cap == 0
                    ? 0.0
                    : (dv(e['populasi']) / cap).clamp(0, 1).toDouble();
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 6, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: XText(
                                '${e['nama']}',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: kInk,
                                ),
                              ),
                            ),
                            ChipTag('${e['status']}'),
                            recordActions(
                              c,
                              onEdit: () => edit(c, e),
                              onDelete: () async {
                                if (await confirmDelete(
                                  c,
                                  'Kandang ${e['nama']}',
                                )) {
                                  await store.remove('kandang', '${e['id']}');
                                  if (c.mounted) snack(c, 'Data terhapus.');
                                }
                              },
                            ),
                          ],
                        ),
                        XText(
                          '${e['tipe']} • Umur ${groupNum(dv(e['umurMinggu']))} minggu • Masuk ${dateId('${e['tanggalMasuk']}')}',
                          style: const TextStyle(color: kMuted, fontSize: 13),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: XText(
                                '${groupNum(dv(e['populasi']))} / ${groupNum(cap)} ekor',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            XText(
                              '${dec(ratio * 100, 0)}% terisi',
                              style: const TextStyle(color: kMuted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 9,
                            backgroundColor: kGreen.withValues(alpha: 0.12),
                            valueColor: const AlwaysStoppedAnimation(kYellow),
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

// ---------- Produksi ----------
class ProduksiPage extends StatefulWidget {
  const ProduksiPage({super.key, required this.store});
  final Store store;
  @override
  State<ProduksiPage> createState() => _ProduksiPageState();
}

class _ProduksiPageState extends State<ProduksiPage> {
  final ctrls = <String, TextEditingController>{};
  String? kandang;
  String? editingId;
  static const keys = [
    'tanggal',
    'telurButir',
    'telurKg',
    'pakanKg',
    'ayamHidup',
    'mati',
    'afkir',
  ];

  @override
  void initState() {
    super.initState();
    for (final k in keys) {
      ctrls[k] = TextEditingController(
        text: k == 'tanggal'
            ? todayIso()
            : (k == 'mati' || k == 'afkir' ? '0' : ''),
      )..addListener(() => setState(() {}));
    }
    final ks = widget.store.of('kandang');
    kandang = ks.isEmpty ? 'Kandang A' : '${ks.first['nama']}';
    ctrls['ayamHidup']!.text = widget.store.populasi > 0
        ? '${widget.store.populasi}'
        : '';
  }

  @override
  void dispose() {
    for (final c in ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  double get butir => dv(ctrls['telurButir']!.text);
  double get telurKg => dv(ctrls['telurKg']!.text);
  double get pakanKg => dv(ctrls['pakanKg']!.text);
  double get ayam => dv(ctrls['ayamHidup']!.text);
  double get hdp => ayam == 0 ? 0 : butir / ayam * 100;
  double get fcr => telurKg == 0 ? 0 : pakanKg / telurKg;

  void loadRec(Rec e) {
    setState(() {
      editingId = '${e['id']}';
      kandang = '${e['kandang']}';
      for (final k in keys) {
        ctrls[k]!.text = '${e[k] ?? ''}';
      }
    });
  }

  void reset() {
    setState(() {
      editingId = null;
      ctrls['tanggal']!.text = todayIso();
      for (final k in ['telurButir', 'telurKg', 'pakanKg']) {
        ctrls[k]!.clear();
      }
      ctrls['mati']!.text = '0';
      ctrls['afkir']!.text = '0';
    });
  }

  void save() {
    if (butir <= 0 || telurKg <= 0 || pakanKg <= 0 || ayam <= 0) {
      snack(
        context,
        'Isi telur (butir dan kg), pakan, dan ayam hidup terlebih dahulu.',
      );
      return;
    }
    widget.store.upsert('produksi', {
      'id': editingId ?? newId(),
      'tanggal': ctrls['tanggal']!.text.trim(),
      'kandang': kandang,
      'telurButir': butir,
      'telurKg': telurKg,
      'pakanKg': pakanKg,
      'ayamHidup': ayam,
      'mati': dv(ctrls['mati']!.text),
      'afkir': dv(ctrls['afkir']!.text),
    });
    snack(
      context,
      editingId == null ? 'Produksi tersimpan.' : 'Produksi diperbarui.',
    );
    reset();
  }

  Widget numField(String key, String label) => Expanded(
    child: TextField(
      controller: ctrls[key],
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: tx(label)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final kandangNames = s
        .of('kandang')
        .map((e) => '${e['nama']}')
        .toSet()
        .toList();
    if (kandang != null && !kandangNames.contains(kandang)) {
      kandangNames.insert(0, kandang!);
    }
    final hist = [...s.of('produksi')]
      ..sort((a, b) => '${b['tanggal']}'.compareTo('${a['tanggal']}'));
    return Scaffold(
      appBar: AppBar(title: const XText('Produksi Harian')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  XText(
                    editingId == null
                        ? 'Catat produksi'
                        : 'Ubah catatan produksi',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: kInk,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: kandangNames.contains(kandang)
                              ? kandang
                              : null,
                          decoration: InputDecoration(labelText: tx('Kandang')),
                          items: kandangNames
                              .map(
                                (o) =>
                                    DropdownMenuItem(value: o, child: XText(o)),
                              )
                              .toList(),
                          onChanged: (v) => setState(() => kandang = v),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: ctrls['tanggal'],
                          decoration: InputDecoration(
                            labelText: tx('Tanggal'),
                            hintText: tx('YYYY-MM-DD'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      numField('telurButir', 'Telur (butir)'),
                      const SizedBox(width: 12),
                      numField('telurKg', 'Telur (kg)'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      numField('pakanKg', 'Pakan (kg)'),
                      const SizedBox(width: 12),
                      numField('ayamHidup', 'Ayam hidup (ekor)'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      numField('mati', 'Mati (ekor)'),
                      const SizedBox(width: 12),
                      numField('afkir', 'Afkir (ekor)'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: kGreen.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceAround,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        _calc('HDP', '${dec(hdp)}%'),
                        _calc('FCR', dec(fcr, 2)),
                        _calc(
                          'Pakan/ekor',
                          ayam == 0
                              ? '-'
                              : '${dec(pakanKg * 1000 / ayam, 0)} g',
                        ),
                        _calc(
                          'Berat telur',
                          butir == 0
                              ? '-'
                              : '${dec(telurKg * 1000 / butir, 0)} g',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (editingId != null) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: reset,
                            child: const XText('Batal ubah'),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: save,
                          icon: const Icon(Icons.save_outlined),
                          label: XText(
                            editingId == null
                                ? 'Simpan produksi'
                                : 'Simpan perubahan',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SectionTitle('Riwayat produksi'),
          if (hist.isEmpty)
            const EmptyState(
              icon: Icons.egg_outlined,
              text: 'Belum ada catatan produksi.',
            )
          else
            for (final e in hist)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                    leading: CircleAvatar(
                      backgroundColor: kYellow.withValues(alpha: 0.25),
                      child: const Icon(
                        Icons.egg_outlined,
                        color: Color(0xFF9A6700),
                      ),
                    ),
                    title: XText(
                      '${groupNum(dv(e['telurButir']))} butir • ${dec(dv(e['telurKg']))} kg',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: XText(
                      '${dateId('${e['tanggal']}')} • ${e['kandang']}\nHDP ${dec(s.hdpOf(e))}% • FCR ${dec(s.fcrOf(e), 2)} • Pakan ${dec(dv(e['pakanKg']), 0)} kg • Mati ${groupNum(dv(e['mati']))}',
                    ),
                    isThreeLine: true,
                    trailing: recordActions(
                      context,
                      onEdit: () => loadRec(e),
                      onDelete: () async {
                        if (await confirmDelete(
                          context,
                          'Catatan produksi ${dateId('${e['tanggal']}')}',
                        )) {
                          await s.remove('produksi', '${e['id']}');
                          if (context.mounted) snack(context, 'Data terhapus.');
                        }
                      },
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _calc(String label, String value) => Column(
    children: [
      XText(
        value,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w900,
          color: kGreenDark,
        ),
      ),
      const SizedBox(height: 2),
      XText(
        label,
        style: const TextStyle(
          fontSize: 11,
          color: kMuted,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

// ---------- Kesehatan ----------
class KesehatanPage extends StatelessWidget {
  const KesehatanPage({super.key, required this.store});
  final Store store;

  List<F> fields() => [
    const F(
      'jenis',
      'Jenis',
      type: 'select',
      options: ['Vaksin', 'Obat', 'Vitamin', 'Pemeriksaan', 'Sanitasi'],
    ),
    const F('nama', 'Nama tindakan / produk'),
    F(
      'kandang',
      'Kandang',
      type: 'select',
      options: [
        'Semua kandang',
        ...store.of('kandang').map((e) => '${e['nama']}'),
      ],
    ),
    const F('tanggal', 'Tanggal', type: 'date'),
    const F('dosis', 'Dosis / cara pemberian'),
    const F('jumlah', 'Jumlah ayam (ekor)', type: 'num'),
    const F('biaya', 'Biaya (Rp)', type: 'num'),
    const F('jadwalBerikut', 'Jadwal berikutnya', type: 'date'),
    const F('catatan', 'Catatan'),
  ];
  static const numKeys = ['jumlah', 'biaya'];

  Future<void> edit(BuildContext c, [Rec? r]) async {
    final fs = fields();
    final v = await showForm(
      c,
      title: r == null ? 'Tambah catatan kesehatan' : 'Ubah catatan kesehatan',
      fields: fs,
      initial: initFrom(r, fs, {
        'tanggal': todayIso(),
        'jadwalBerikut': daysAgo(-14),
        'biaya': '0',
      }),
    );
    if (v == null || !c.mounted) return;
    store.upsert('kesehatan', recFrom(v, numKeys, id: r?['id'] as String?));
    snack(c, 'Catatan kesehatan tersimpan.');
  }

  IconData iconOf(String jenis) => switch (jenis) {
    'Vaksin' => Icons.vaccines_outlined,
    'Obat' => Icons.medication_outlined,
    'Vitamin' => Icons.local_drink_outlined,
    'Sanitasi' => Icons.cleaning_services_outlined,
    _ => Icons.monitor_heart_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final list = [...store.of('kesehatan')]
      ..sort((a, b) => '${b['tanggal']}'.compareTo('${a['tanggal']}'));
    return Scaffold(
      appBar: AppBar(
        title: const XText('Kesehatan Ayam'),
        actions: [
          IconButton(
            tooltip: tx('Jadwal vaksin & obat'),
            icon: const Icon(Icons.event_note_outlined),
            onPressed: () =>
                pushPage(context, store, () => JadwalPage(store: store)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => edit(context),
        icon: const Icon(Icons.add),
        label: const XText('Catatan'),
      ),
      body: list.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: EmptyState(
                icon: Icons.health_and_safety_outlined,
                text: 'Belum ada catatan vaksin, obat, atau pemeriksaan.',
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (c, i) {
                final e = list[i];
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
                    leading: CircleAvatar(
                      backgroundColor: kGreen.withValues(alpha: 0.12),
                      child: Icon(iconOf('${e['jenis']}'), color: kGreen),
                    ),
                    title: XText(
                      '${e['nama']}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: XText(
                      '${e['jenis']} • ${e['kandang']} • ${dateId('${e['tanggal']}')}\nDosis: ${e['dosis']} • ${groupNum(dv(e['jumlah']))} ekor • ${rp(dv(e['biaya']))}\nBerikutnya: ${dateId('${e['jadwalBerikut']}')}${'${e['catatan']}'.isEmpty ? '' : ' • ${e['catatan']}'}',
                    ),
                    isThreeLine: true,
                    trailing: recordActions(
                      c,
                      onEdit: () => edit(c, e),
                      onDelete: () async {
                        if (await confirmDelete(c, 'Catatan ${e['nama']}')) {
                          await store.remove('kesehatan', '${e['id']}');
                          if (c.mounted) snack(c, 'Data terhapus.');
                        }
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// ---------- Gudang ----------
class GudangPage extends StatelessWidget {
  const GudangPage({super.key, required this.store});
  final Store store;
  static const fields = [
    F('nama', 'Nama barang'),
    F(
      'kategori',
      'Kategori',
      type: 'select',
      options: [
        'Pakan',
        'Bahan pakan',
        'Kemasan',
        'Obat dan vitamin',
        'Sanitasi',
        'Peralatan',
        'Lainnya',
      ],
    ),
    F('stok', 'Stok saat ini', type: 'num'),
    F(
      'satuan',
      'Satuan',
      type: 'select',
      options: ['kg', 'karung', 'ikat', 'botol', 'liter', 'pcs', 'tray', 'dus'],
    ),
    F('stokMin', 'Stok minimum (peringatan)', type: 'num'),
    F('hargaSatuan', 'Harga per satuan (Rp)', type: 'num'),
    F('ambangHari', 'Peringatan bila cukup (hari, khusus pakan)', type: 'num'),
    F('supplier', 'Supplier'),
  ];
  static const numKeys = ['stok', 'stokMin', 'hargaSatuan', 'ambangHari'];

  Future<void> edit(BuildContext c, [Rec? r]) async {
    final v = await showForm(
      c,
      title: r == null ? 'Tambah barang' : 'Ubah barang',
      fields: fields,
      initial: initFrom(r, fields),
    );
    if (v == null || !c.mounted) return;
    final rec = recFrom(v, numKeys, id: r?['id'] as String?);
    store.upsert('gudang', rec);
    final selisih = dv(rec['stok']) - (r == null ? 0 : dv(r['stok']));
    if (selisih != 0) {
      store.catatMutasi(
        rec,
        selisih > 0 ? 'Masuk' : 'Keluar',
        selisih.abs(),
        r == null
            ? 'Stok awal barang baru'
            : 'Penyesuaian stok dari ubah barang',
      );
    }
    snack(c, 'Barang tersimpan.');
  }

  void adjust(Rec e, double delta) {
    final copy = Map<String, dynamic>.from(e);
    final baru = (dv(e['stok']) + delta).clamp(0, double.infinity).toDouble();
    copy['stok'] = baru;
    store.upsert('gudang', copy);
    final selisih = baru - dv(e['stok']);
    if (selisih != 0) {
      store.catatMutasi(
        copy,
        selisih > 0 ? 'Masuk' : 'Keluar',
        selisih.abs(),
        'Penyesuaian stok cepat di Gudang',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = store.of('gudang');
    final nilai = list.fold(
      0.0,
      (a, e) => a + dv(e['stok']) * dv(e['hargaSatuan']),
    );
    final unreadStokAlerts = store.unreadAlerts
        .where((a) => a['jenis'] == 'stok')
        .toList();
    final canEdit = store.canEdit('gudang');
    return Scaffold(
      appBar: AppBar(
        title: const XText('Gudang'),
        actions: [
          IconButton(
            tooltip: tx('Mutasi stok'),
            icon: const Icon(Icons.swap_vert_outlined),
            onPressed: () =>
                pushPage(context, store, () => MutasiStokPage(store: store)),
          ),
        ],
      ),
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(
              heroTag: null,
              onPressed: () => edit(context),
              icon: const Icon(Icons.add),
              label: const XText('Barang'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
        children: [
          Card(
            color: kGreen,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  const Icon(
                    Icons.inventory_2_outlined,
                    color: kYellow,
                    size: 34,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        XText(
                          canEdit ? 'Nilai persediaan' : 'Isi gudang',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        XText(
                          canEdit ? rp(nilai) : '${list.length} jenis barang',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        XText(
                          '${list.length} jenis barang • ${store.stokMenipis.length} menipis',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (unreadStokAlerts.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              color: const Color(0xFFFBE9E7),
              child: ListTile(
                leading: const Icon(Icons.warning_amber_outlined, color: kRed),
                title: XText(
                  unreadStokAlerts.map((a) => a['judul']).join(', '),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: kRed,
                  ),
                ),
                subtitle: XText(
                  'Rata-rata pemakaian ${dec(store.rataPakanHarian)} kg/hari',
                ),
                trailing: TextButton(
                  onPressed: () => store.markAlertsRead(unreadStokAlerts),
                  child: const XText('Tandai dibaca'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (list.isEmpty)
            const EmptyState(
              icon: Icons.warehouse_outlined,
              text: 'Gudang masih kosong. Tambahkan pakan, kemasan, dan obat.',
            )
          else
            for (final e in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: XText(
                                '${e['nama']}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: kInk,
                                ),
                              ),
                            ),
                            if (dv(e['stok']) <= dv(e['stokMin']))
                              const ChipTag('Menipis', color: kRed),
                            if (canEdit)
                              recordActions(
                                context,
                                onEdit: () => edit(context, e),
                                onDelete: () async {
                                  if (await confirmDelete(
                                    context,
                                    'Barang ${e['nama']}',
                                  )) {
                                    await store.remove('gudang', '${e['id']}');
                                    if (context.mounted)
                                      snack(context, 'Data terhapus.');
                                  }
                                },
                              ),
                          ],
                        ),
                        XText(
                          '${e['kategori']} • ${e['supplier']} • ${rp(dv(e['hargaSatuan']))}/${e['satuan']}',
                          style: const TextStyle(color: kMuted, fontSize: 13),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            if (canEdit)
                              IconButton.filledTonal(
                                onPressed: () => adjust(e, -1),
                                icon: const Icon(Icons.remove),
                                tooltip: tx('Kurangi 1'),
                              ),
                            Expanded(
                              child: Column(
                                children: [
                                  XText(
                                    '${groupNum(dv(e['stok']))} ${e['satuan']}',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      color: kGreenDark,
                                    ),
                                  ),
                                  XText(
                                    'minimum ${groupNum(dv(e['stokMin']))} - nilai ${rp(dv(e['stok']) * dv(e['hargaSatuan']))}${'${e['kategori']}'.contains('akan') ? ' - cukup ${store.estimasiHariPakan(e).isFinite ? dec(store.estimasiHariPakan(e)) : '-'} hari (ambang ${groupNum(dv(e['ambangHari']) > 0 ? dv(e['ambangHari']) : 7)} hari)' : ''}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: kMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (canEdit)
                              IconButton.filled(
                                onPressed: () => adjust(e, 1),
                                icon: const Icon(Icons.add),
                                tooltip: tx('Tambah 1'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

// ---------- navigasi per hari (POS & Jurnal) ----------
class DayNavigator extends StatelessWidget {
  const DayNavigator({super.key, required this.iso, required this.onChanged});
  final String iso;
  final ValueChanged<String> onChanged;

  Future<void> pick(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(iso) ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: 'Pilih tanggal transaksi',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null) onChanged(isoOf(picked));
  }

  @override
  Widget build(BuildContext context) {
    final isToday = iso == todayIso();
    return Material(
      color: Colors.white,
      shape: StadiumBorder(
        side: BorderSide(color: kGreen.withValues(alpha: 0.25)),
      ),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            IconButton(
              tooltip: tx('Hari sebelumnya'),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 38, height: 48),
              padding: EdgeInsets.zero,
              onPressed: () => onChanged(shiftIso(iso, -1)),
              icon: const Icon(Icons.chevron_left, size: 22),
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => pick(context),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.calendar_month_outlined,
                      size: 17,
                      color: kGreen,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: XText(
                        isToday
                            ? 'Hari ini • ${dateShortId(iso)}'
                            : dateShortId(iso),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: kInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: tx('Hari berikutnya'),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 38, height: 48),
              padding: EdgeInsets.zero,
              onPressed: isToday ? null : () => onChanged(shiftIso(iso, 1)),
              icon: const Icon(Icons.chevron_right, size: 22),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bar bawah POS/Jurnal: tanggal compact selalu terlihat, tidak menimpa daftar.
Widget dayBottomBar({required Widget date, Widget? action}) => SafeArea(
  top: false,
  child: Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    child: Row(
      children: [
        Expanded(child: date),
        if (action != null) ...[const SizedBox(width: 10), action],
      ],
    ),
  ),
);

class ExportDayButtons extends StatelessWidget {
  const ExportDayButtons({
    super.key,
    required this.onExcel,
    required this.onPdf,
  });
  final VoidCallback onExcel;
  final VoidCallback onPdf;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: OutlinedButton.icon(
          onPressed: onExcel,
          icon: const Icon(Icons.table_view_outlined, size: 18),
          label: const XText('Ekspor Excel'),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: OutlinedButton.icon(
          onPressed: onPdf,
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: const XText('Ekspor PDF'),
        ),
      ),
    ],
  );
}

// ---------- Penjualan POS ----------
class PenjualanPage extends StatefulWidget {
  const PenjualanPage({super.key, required this.store});
  final Store store;
  @override
  State<PenjualanPage> createState() => _PenjualanPageState();
}

class _PenjualanPageState extends State<PenjualanPage> {
  final produk = TextEditingController(text: 'Telur ayam (per kg)');
  final pembeli = TextEditingController();
  final qty = TextEditingController(text: '1');
  final harga = TextEditingController(text: '27000');
  final diskon = TextEditingController(text: '0');
  final bayar = TextEditingController();
  String satuan = 'kg';
  String metodeBayar = 'Tunai';
  String? buktiBase64;
  String? editingId;
  String? editingDate;
  String selectedDate = todayIso();

  @override
  void initState() {
    super.initState();
    for (final c in [produk, pembeli, qty, harga, diskon, bayar]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [produk, pembeli, qty, harga, diskon, bayar]) {
      c.dispose();
    }
    super.dispose();
  }

  double get total => dv(qty.text) * dv(harga.text) - dv(diskon.text);
  double get kembali => dv(bayar.text) - total;

  void loadRec(Rec e) {
    setState(() {
      editingId = '${e['id']}';
      editingDate = '${e['tanggal']}';
      selectedDate = '${e['tanggal']}';
      produk.text = '${e['produk']}';
      pembeli.text = '${e['pembeli']}';
      qty.text = '${e['qty']}';
      harga.text = '${e['harga']}';
      diskon.text = '${e['diskon']}';
      bayar.text = '${e['bayar']}';
      satuan = '${e['satuan']}';
      metodeBayar = '${e['metodeBayar'] ?? 'Tunai'}';
      buktiBase64 = (e['buktiBase64'] as String?)?.isEmpty ?? true
          ? null
          : e['buktiBase64'] as String?;
    });
  }

  void reset() {
    setState(() {
      editingId = null;
      editingDate = null;
      pembeli.clear();
      qty.text = '1';
      diskon.text = '0';
      bayar.clear();
      metodeBayar = 'Tunai';
      buktiBase64 = null;
    });
  }

  void save() {
    if (produk.text.trim().isEmpty ||
        dv(qty.text) <= 0 ||
        dv(harga.text) <= 0) {
      snack(context, 'Isi produk, jumlah, dan harga terlebih dahulu.');
      return;
    }
    final rec = <String, dynamic>{
      'id': editingId ?? newId(),
      'tanggal': editingDate ?? selectedDate,
      'produk': produk.text.trim(),
      'pembeli': pembeli.text.trim().isEmpty
          ? 'Pembeli umum'
          : pembeli.text.trim(),
      'qty': dv(qty.text),
      'satuan': satuan,
      'harga': dv(harga.text),
      'diskon': dv(diskon.text),
      'bayar': bayar.text.trim().isEmpty ? total : dv(bayar.text),
      'metodeBayar': metodeBayar,
      if (buktiBase64 != null) 'buktiBase64': buktiBase64,
      'kasir': '${widget.store.user?['name'] ?? ''}',
    };
    widget.store.upsert('penjualan', rec);
    snack(context, 'Transaksi tersimpan: ${rp(total)}.');
    reset();
    PrinterService.autoPrint().then((auto) {
      if (auto && mounted) printPosReceipt(context, widget.store, rec);
    });
  }

  Future<void> editProduk([Rec? e, String? barcodeBaru]) async {
    final nama = TextEditingController(text: '${e?['nama'] ?? ''}');
    final label = TextEditingController(text: '${e?['label'] ?? ''}');
    final satuanC = TextEditingController(text: '${e?['satuan'] ?? 'kg'}');
    final hargaC = TextEditingController(text: '${e?['harga'] ?? ''}');
    final barcodeC = TextEditingController(
      text: barcodeBaru ?? '${e?['barcode'] ?? ''}',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: XText(e == null ? 'Tambah produk POS' : 'Ubah produk POS'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nama,
                decoration: InputDecoration(labelText: tx('Nama produk')),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: label,
                decoration: InputDecoration(
                  labelText: tx('Label chip (boleh kosong)'),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: barcodeC,
                      decoration: InputDecoration(
                        labelText: tx('Barcode (boleh kosong)'),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: tx('Pindai barcode'),
                    icon: const Icon(Icons.barcode_reader, color: kGreen),
                    onPressed: () async {
                      final code = await scanOrTypeBarcode(context);
                      if (code != null) barcodeC.text = code;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: satuanC,
                      decoration: InputDecoration(labelText: tx('Satuan')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: hargaC,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: tx('Harga (Rp)')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          if (e != null)
            TextButton(
              onPressed: () async {
                Navigator.pop(c, false);
                if (await confirmDelete(context, 'Produk ${e['nama']}')) {
                  await widget.store.remove('produkPos', '${e['id']}');
                  if (mounted) snack(context, 'Produk terhapus.');
                }
              },
              child: const XText('Hapus', style: TextStyle(color: kRed)),
            ),
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const XText('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const XText('Simpan'),
          ),
        ],
      ),
    );
    if (ok == true) {
      if (nama.text.trim().isEmpty ||
          satuanC.text.trim().isEmpty ||
          dv(hargaC.text) < 0) {
        if (mounted) snack(context, 'Isi nama produk dan satuan.');
        return;
      }
      final rec = <String, dynamic>{
        'id': e?['id'] ?? newId(),
        'nama': nama.text.trim(),
        'label': label.text.trim().isEmpty
            ? nama.text.trim()
            : label.text.trim(),
        'satuan': satuanC.text.trim(),
        'harga': dv(hargaC.text),
        'barcode': barcodeC.text.trim(),
        'urutan': e?['urutan'] ?? (widget.store.of('produkPos').length + 1),
      };
      widget.store.upsert('produkPos', rec);
      setState(() {
        produk.text = '${rec['nama']}';
        satuan = '${rec['satuan']}';
        harga.text = '${rec['harga']}';
      });
      if (mounted) snack(context, 'Produk POS tersimpan.');
    }
  }

  Future<void> kelolaProduk() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const XText(
                'Kelola produk POS',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: kInk,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final e in widget.store.produkPosUrut)
                      ListTile(
                        leading: const Icon(Icons.sell_outlined, color: kGreen),
                        title: XText(
                          '${e['label']}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: XText(
                          '${e['nama']} • ${rp(dv(e['harga']))}/${e['satuan']}'
                          '${'${e['barcode'] ?? ''}'.isEmpty ? '' : ' • barcode ${e['barcode']}'}',
                        ),
                        trailing: recordActions(
                          c,
                          onEdit: () {
                            Navigator.pop(c);
                            editProduk(e);
                          },
                          onDelete: () async {
                            if (await confirmDelete(c, 'Produk ${e['nama']}')) {
                              await widget.store.remove(
                                'produkPos',
                                '${e['id']}',
                              );
                              if (c.mounted) Navigator.pop(c);
                            }
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(c);
                  editProduk();
                },
                icon: const Icon(Icons.add),
                label: const XText('Tambah produk custom'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> pindaiBarcode() async {
    final code = await scanOrTypeBarcode(context);
    if (code == null || !mounted) return;
    final found = widget.store.productByBarcode(code);
    if (found != null) {
      setState(() {
        produk.text = '${found['nama']}';
        satuan = '${found['satuan']}';
        harga.text = '${found['harga']}';
      });
      snack(context, 'Produk ditemukan: ${found['nama']}');
      return;
    }
    final tambah = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const XText('Barcode belum terdaftar'),
        content: XText(
          'Kode $code belum ada di produk POS. Tambahkan sebagai produk baru?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const XText('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const XText('Tambah produk'),
          ),
        ],
      ),
    );
    if (tambah == true && mounted) await editProduk(null, code);
  }

  Future<void> lihatSemuaProduk() async {
    final cari = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setSheetState) {
          final q = cari.text.trim().toLowerCase();
          final hasil = widget.store.produkPosUrut.where((e) {
            return q.isEmpty ||
                '${e['label']} ${e['nama']} ${e['satuan']} ${e['barcode'] ?? ''}'
                    .toLowerCase()
                    .contains(q);
          }).toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                24 + MediaQuery.viewInsetsOf(c).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const XText(
                    'Semua produk',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: kInk,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: cari,
                    autofocus: true,
                    onChanged: (_) => setSheetState(() {}),
                    decoration: InputDecoration(
                      labelText: tx('Cari produk'),
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: hasil.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: XText(
                              'Produk tidak ditemukan.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: kMuted),
                            ),
                          )
                        : ListView(
                            shrinkWrap: true,
                            children: [
                              for (final e in hasil)
                                ListTile(
                                  leading: const Icon(
                                    Icons.sell_outlined,
                                    color: kGreen,
                                  ),
                                  title: XText(
                                    '${e['label']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  subtitle: XText(
                                    '${e['nama']} • ${rp(dv(e['harga']))}/${e['satuan']}',
                                  ),
                                  trailing: produk.text == '${e['nama']}'
                                      ? const Icon(
                                          Icons.check_circle,
                                          color: kGreen,
                                        )
                                      : null,
                                  onTap: () {
                                    setState(() {
                                      produk.text = '${e['nama']}';
                                      satuan = '${e['satuan']}';
                                      harga.text = '${e['harga']}';
                                    });
                                    Navigator.pop(c);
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
    Future<void>.delayed(const Duration(milliseconds: 400), cari.dispose);
  }

  Widget field(TextEditingController c, String label, {bool num = false}) =>
      Expanded(
        child: TextField(
          controller: c,
          keyboardType: num
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(labelText: tx(label)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    if (!s.can('pos')) {
      return RestrictedPage(title: 'Penjualan (POS)', role: s.effectiveRole);
    }
    final list = s.penjualanPada(selectedDate);
    final totalHari = s.penjualanPadaTotal(selectedDate);
    final produkCepat = s.produkPosUrut;
    return Scaffold(
      appBar: AppBar(
        title: const XText('Penjualan (POS)'),
        actions: [
          IconButton(
            tooltip: tx('Printer Bluetooth / USB'),
            icon: const Icon(Icons.print_outlined),
            onPressed: () => pushPage(context, s, () => PrinterPage(store: s)),
          ),
        ],
      ),
      bottomNavigationBar: dayBottomBar(
        date: DayNavigator(
          iso: selectedDate,
          onChanged: (v) => setState(() {
            selectedDate = v;
            editingId = null;
            editingDate = null;
          }),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  XText(
                    editingId == null ? 'Transaksi baru' : 'Ubah transaksi',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: kInk,
                    ),
                  ),
                  const SizedBox(height: 4),
                  XText(
                    dateLongId(editingDate ?? selectedDate),
                    style: const TextStyle(fontSize: 12.5, color: kMuted),
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 3.4,
                    children: [
                      for (final p in produkCepat.take(6))
                        InkWell(
                          onLongPress: () => editProduk(p),
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() {
                            produk.text = '${p['nama']}';
                            satuan = '${p['satuan']}';
                            harga.text = '${p['harga']}';
                          }),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: produk.text == '${p['nama']}'
                                  ? kYellow.withValues(alpha: 0.45)
                                  : kBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: produk.text == '${p['nama']}'
                                    ? kYellow
                                    : kMuted.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (produk.text == '${p['nama']}') ...[
                                  const Icon(Icons.check, size: 16),
                                  const SizedBox(width: 4),
                                ],
                                Flexible(
                                  child: XText(
                                    '${p['label']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (produkCepat.length > 6) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: lihatSemuaProduk,
                        icon: const Icon(Icons.grid_view_rounded, size: 18),
                        label: XText(
                          'Lihat semua (${produkCepat.length} produk)',
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () => editProduk(),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              minimumSize: const Size(0, 48),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Icons.add, size: 18),
                            label: const XText(
                              'Produk custom',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13.5),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: pindaiBarcode,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              minimumSize: const Size(0, 48),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Icons.barcode_reader, size: 18),
                            label: const XText(
                              'Pindai barcode',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13.5),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: kelolaProduk,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              minimumSize: const Size(0, 48),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Icons.tune_outlined, size: 18),
                            label: const XText(
                              'Kelola chip',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13.5),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(children: [field(produk, 'Produk')]),
                  const SizedBox(height: 12),
                  Row(children: [field(pembeli, 'Pembeli')]),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      field(qty, 'Jumlah', num: true),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: satuan,
                          decoration: InputDecoration(labelText: tx('Satuan')),
                          items:
                              {
                                    'kg',
                                    'tray',
                                    'butir',
                                    'karung',
                                    'ekor',
                                    'ikat',
                                    satuan,
                                    for (final p in produkCepat)
                                      '${p['satuan']}',
                                  }
                                  .map(
                                    (o) => DropdownMenuItem(
                                      value: o,
                                      child: XText(o),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) => setState(() => satuan = v ?? 'kg'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      field(harga, 'Harga satuan (Rp)', num: true),
                      const SizedBox(width: 12),
                      field(diskon, 'Diskon (Rp)', num: true),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(children: [field(bayar, 'Uang dibayar (Rp)', num: true)]),
                  const SizedBox(height: 14),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'Tunai',
                        label: XText('Tunai'),
                        icon: Icon(Icons.payments_outlined),
                      ),
                      ButtonSegment(
                        value: 'QRIS',
                        label: XText('QRIS'),
                        icon: Icon(Icons.qr_code_2_outlined),
                      ),
                      ButtonSegment(
                        value: 'Transfer',
                        label: XText('Transfer'),
                        icon: Icon(Icons.account_balance_outlined),
                      ),
                    ],
                    selected: {metodeBayar},
                    onSelectionChanged: (v) =>
                        setState(() => metodeBayar = v.first),
                  ),
                  if (metodeBayar == 'QRIS') ...[
                    const SizedBox(height: 12),
                    if ('${s.db.farm['qrisBase64'] ?? ''}'.isEmpty)
                      const XText(
                        'QRIS belum diunggah Pemilik/Admin di menu QRIS.',
                        style: TextStyle(color: kRed, fontSize: 12.5),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: () =>
                            showQrisDialog(context, s, total: total),
                        icon: const Icon(Icons.qr_code_2_outlined),
                        label: XText('Tampilkan QRIS ${rp(total)}'),
                      ),
                  ],
                  if (metodeBayar != 'Tunai') ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final b64 = await pickImageBase64(
                                context,
                                maxSide: 900,
                              );
                              if (b64 != null && b64.isNotEmpty) {
                                setState(() => buktiBase64 = b64);
                              }
                            },
                            icon: const Icon(Icons.attach_file_outlined),
                            label: XText(
                              buktiBase64 == null
                                  ? 'Lampirkan bukti bayar'
                                  : 'Bukti terlampir, ganti',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (buktiBase64 != null)
                          IconButton(
                            tooltip: tx('Lihat bukti'),
                            icon: const Icon(
                              Icons.image_outlined,
                              color: kGreen,
                            ),
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const XText('Bukti bayar'),
                                content: Image.memory(
                                  base64Decode(buktiBase64!),
                                  fit: BoxFit.contain,
                                ),
                                actions: [
                                  FilledButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const XText('Tutup'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: kGreen.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const XText(
                              'Total bayar',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Flexible(
                              child: XText(
                                rp(total),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: kGreenDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const XText(
                              'Kembalian',
                              style: TextStyle(color: kMuted),
                            ),
                            XText(
                              bayar.text.trim().isEmpty ? '-' : rp(kembali),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: kembali < 0 ? kRed : kInk,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (editingId != null) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: reset,
                            child: const XText('Batal ubah'),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: save,
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: const XText('Simpan transaksi'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SectionTitle(
            'Riwayat ${dateId(selectedDate)}',
            action: ChipTag(rp(totalHari)),
          ),
          ExportDayButtons(
            onExcel: () => exportFileAction(
              context,
              name: 'xerafarm-pos-$selectedDate.xlsx',
              mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
              bytes: exportPosDayXlsx(s, selectedDate),
            ),
            onPdf: () => exportFileAction(
              context,
              name: 'xerafarm-pos-$selectedDate.pdf',
              mime: 'application/pdf',
              bytes: exportPosDayPdf(s, selectedDate),
            ),
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            EmptyState(
              icon: Icons.point_of_sale_outlined,
              text:
                  'Belum ada transaksi penjualan pada ${dateId(selectedDate)}.',
            )
          else
            for (final e in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                    leading: CircleAvatar(
                      backgroundColor: kGreen.withValues(alpha: 0.12),
                      child: const Icon(
                        Icons.shopping_bag_outlined,
                        color: kGreen,
                      ),
                    ),
                    title: XText(
                      '${e['produk']}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        XText(
                          '${e['pembeli']} • ${dateId('${e['tanggal']}')} • ${e['metodeBayar'] ?? 'Tunai'}${'${e['buktiBase64'] ?? ''}'.isNotEmpty ? ' • bukti terlampir' : ''}\n${groupNum(dv(e['qty']))} ${e['satuan']} x ${rp(dv(e['harga']))}${dv(e['diskon']) > 0 ? ' • diskon ${rp(dv(e['diskon']))}' : ''}',
                        ),
                        const SizedBox(height: 4),
                        XText(
                          rp(totalJual(e)),
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: kGreenDark,
                          ),
                        ),
                      ],
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: tx('Cetak struk'),
                          icon: const Icon(Icons.print_outlined, color: kGreen),
                          onPressed: () => printPosReceipt(context, s, e),
                        ),
                        recordActions(
                          context,
                          onEdit: () => loadRec(e),
                          onDelete: () async {
                            if (await confirmDelete(
                              context,
                              'Transaksi ${e['produk']}',
                            )) {
                              await s.remove('penjualan', '${e['id']}');
                              if (context.mounted) {
                                snack(context, 'Data terhapus.');
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

// ---------- Printer Bluetooth / USB ESC/POS ----------
class PrinterService {
  static const _ch = MethodChannel('id.irfan.xerafarm/printer');
  static Future<dynamic> call(
    String method, [
    Map<String, dynamic>? args,
  ]) async {
    try {
      return await _ch.invokeMethod(method, args);
    } on MissingPluginException {
      throw PlatformException(
        code: 'unsupported',
        message: 'Printer Bluetooth/USB tersedia di Android. Di iOS, printer Bluetooth klasik harus bersertifikat MFi dan USB OTG tidak didukung iPhone.',
      );
    }
  }

  static Future<int> paperWidth() async {
    final p = await SharedPreferences.getInstance();
    return p.getInt('xf_printer_paper') ?? 58;
  }

  static Future<void> setPaperWidth(int v) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('xf_printer_paper', v);
  }

  static Future<bool> autoPrint() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool('xf_printer_auto') ?? false;
  }

  static Future<void> setAutoPrint(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('xf_printer_auto', v);
  }

  static Future<String> printBytes(Uint8List bytes) async {
    final status = await call('status');
    final map = status is Map ? Map<String, dynamic>.from(status) : {};
    if (map['bluetoothConnected'] == true) {
      return '${await call('printBluetooth', {'bytes': bytes})}';
    }
    if (map['usbConnected'] == true) {
      return '${await call('printUsb', {'bytes': bytes})}';
    }
    throw PlatformException(
      code: 'not_connected',
      message: 'Printer belum terhubung. Buka menu Printer, scan, lalu connect dulu.',
    );
  }
}

Uint8List escPosReceipt(Store s, Rec e, {int paperMm = 58}) {
  final width = paperMm >= 80 ? 48 : 32;
  final out = BytesBuilder();
  void raw(List<int> b) => out.add(b);
  void line([String t = '']) {
    var text = t.replaceAll(RegExp(r'[^\x20-\x7E]'), '');
    while (text.length > width) {
      out.add(latin1.encode('${text.substring(0, width)}\n'));
      text = text.substring(width);
    }
    out.add(latin1.encode('$text\n'));
  }

  String pair(String a, String b) {
    final space = width - a.length - b.length;
    return space > 0 ? '$a${' ' * space}$b' : '$a $b';
  }

  raw([0x1B, 0x40]); // init
  raw([0x1B, 0x61, 1, 0x1B, 0x45, 1, 0x1D, 0x21, 0x11]);
  line('${s.db.farm['nama']}');
  raw([0x1D, 0x21, 0, 0x1B, 0x45, 0]);
  line('XeraFarm');
  line('${s.db.farm['lokasi']}');
  raw([0x1B, 0x61, 0]);
  line('-' * width);
  line(pair('Tanggal', dateId('${e['tanggal']}')));
  line(pair('Pembeli', '${e['pembeli']}'));
  line('-' * width);
  line('${e['produk']}');
  line(
    pair(
      '${groupNum(dv(e['qty']))} ${e['satuan']} x ${rp(dv(e['harga']))}',
      rp(dv(e['qty']) * dv(e['harga'])),
    ),
  );
  if (dv(e['diskon']) > 0) line(pair('Diskon', '-${rp(dv(e['diskon']))}'));
  line('-' * width);
  raw([0x1B, 0x45, 1]);
  line(pair('TOTAL', rp(totalJual(e))));
  raw([0x1B, 0x45, 0]);
  line(pair('Bayar', rp(dv(e['bayar']))));
  line(pair('Kembali', rp(dv(e['bayar']) - totalJual(e))));
  line('-' * width);
  raw([0x1B, 0x61, 1]);
  line('Terima kasih');
  raw([
    0x1B,
    0x61,
    0,
    0x0A,
    0x0A,
    0x0A,
    0x1D,
    0x56,
    0x42,
    0x00,
  ]); // feed + partial cut
  return out.toBytes();
}

Uint8List escPosTest(Store s, {int paperMm = 58}) => escPosReceipt(s, {
  'tanggal': todayIso(),
  'pembeli': 'Tes printer',
  'produk': 'Tes cetak XeraFarm',
  'qty': 1,
  'satuan': 'pcs',
  'harga': 0,
  'diskon': 0,
  'bayar': 0,
}, paperMm: paperMm);

Future<void> printPosReceipt(BuildContext context, Store s, Rec e) async {
  try {
    final paper = await PrinterService.paperWidth();
    final msg = await PrinterService.printBytes(
      escPosReceipt(s, e, paperMm: paper),
    );
    if (context.mounted) snack(context, msg);
  } on PlatformException catch (err) {
    if (context.mounted) snack(context, err.message ?? 'Printer gagal.');
  } catch (err) {
    if (context.mounted) snack(context, 'Printer gagal: $err');
  }
}

class PrinterPage extends StatefulWidget {
  const PrinterPage({super.key, required this.store});
  final Store store;
  @override
  State<PrinterPage> createState() => _PrinterPageState();
}

class _PrinterPageState extends State<PrinterPage> {
  List<Rec> bluetooth = [];
  List<Rec> usb = [];
  Map<String, dynamic> status = {};
  int paper = 58;
  bool auto = false;
  bool busy = false;
  String? message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    paper = await PrinterService.paperWidth();
    auto = await PrinterService.autoPrint();
    await _refresh(silent: true);
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<void> Function() fn) async {
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await fn();
    } on PlatformException catch (e) {
      message = e.message ?? e.code;
    } catch (e) {
      message = '$e';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _refresh({bool silent = false}) async {
    try {
      final st = await PrinterService.call('status');
      if (st is Map) status = Map<String, dynamic>.from(st);
      final u = await PrinterService.call('listUsb');
      if (u is List)
        usb = u.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } on PlatformException catch (e) {
      if (!silent) message = e.message;
    }
    if (mounted) setState(() {});
  }

  Future<void> _scanBluetooth() => _run(() async {
    message = 'Memindai Bluetooth sekitar 6 detik...';
    setState(() {});
    final r = await PrinterService.call('scanBluetooth');
    if (r is List) {
      bluetooth = r.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    await _refresh(silent: true);
    message = bluetooth.isEmpty
        ? 'Tidak ditemukan. Nyalakan printer, dekatkan HP, lalu scan lagi.'
        : '${bluetooth.length} perangkat ditemukan.';
  });

  @override
  Widget build(BuildContext context) {
    final btConnected = status['bluetoothConnected'] == true;
    final usbConnected = status['usbConnected'] == true;
    return Scaffold(
      appBar: AppBar(title: const XText('Printer POS')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  XText(
                    btConnected
                        ? 'Bluetooth terhubung: ${status['bluetoothName'] ?? ''}'
                        : usbConnected
                        ? 'USB terhubung: ${status['usbName'] ?? ''}'
                        : 'Printer belum terhubung',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: kInk,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const XText(
                    'Android: Bluetooth klasik ESC/POS dan USB OTG. iOS: USB OTG tidak didukung iPhone, Bluetooth klasik harus printer MFi/BLE khusus.',
                    style: TextStyle(color: kMuted, fontSize: 12.5),
                  ),
                  if (message != null) ...[
                    const SizedBox(height: 10),
                    XText(
                      message!,
                      style: const TextStyle(
                        color: kGreenDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 58, label: XText('Kertas 58 mm')),
                      ButtonSegment(value: 80, label: XText('Kertas 80 mm')),
                    ],
                    selected: {paper},
                    onSelectionChanged: (v) async {
                      paper = v.first;
                      await PrinterService.setPaperWidth(paper);
                      setState(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const XText('Cetak otomatis setelah simpan POS'),
                    value: auto,
                    onChanged: (v) async {
                      auto = v;
                      await PrinterService.setAutoPrint(v);
                      setState(() {});
                    },
                  ),
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () => _run(() async {
                            message = await PrinterService.printBytes(
                              escPosTest(widget.store, paperMm: paper),
                            );
                          }),
                    icon: const Icon(Icons.print_outlined),
                    label: const XText('Test print'),
                  ),
                ],
              ),
            ),
          ),
          const SectionTitle('Bluetooth'),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: busy ? null : _scanBluetooth,
                  icon: const Icon(Icons.bluetooth_searching),
                  label: const XText('Scan Bluetooth'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () => _run(() async {
                          message =
                              '${await PrinterService.call('disconnectBluetooth')}';
                          await _refresh(silent: true);
                        }),
                  icon: const Icon(Icons.bluetooth_disabled),
                  label: const XText('Putuskan'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (bluetooth.isEmpty)
            const EmptyState(
              icon: Icons.bluetooth_outlined,
              text: 'Belum ada hasil scan Bluetooth.',
            )
          else
            for (final d in bluetooth)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: const Icon(Icons.print_outlined, color: kGreen),
                    title: XText(
                      '${d['name']}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: XText(
                      '${d['address']} • ${d['bonded'] == true ? 'Sudah pair' : 'Belum pair'}',
                    ),
                    trailing: Wrap(
                      spacing: 6,
                      children: [
                        if (d['bonded'] != true)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => _run(() async {
                                    message =
                                        '${await PrinterService.call('pairBluetooth', {'address': '${d['address']}'})}';
                                  }),
                            child: const XText('Pair'),
                          ),
                        FilledButton(
                          onPressed: busy
                              ? null
                              : () => _run(() async {
                                  message =
                                      '${await PrinterService.call('connectBluetooth', {'address': '${d['address']}'})}';
                                  await _refresh(silent: true);
                                }),
                          child: const XText('Connect'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          const SectionTitle('USB OTG (Android)'),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () => _run(() async {
                          await _refresh();
                          message = usb.isEmpty
                              ? 'Printer USB tidak ditemukan. Colok kabel OTG lalu refresh.'
                              : '${usb.length} perangkat USB ditemukan.';
                        }),
                  icon: const Icon(Icons.usb_outlined),
                  label: const XText('Scan USB'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () => _run(() async {
                          message =
                              '${await PrinterService.call('disconnectUsb')}';
                          await _refresh(silent: true);
                        }),
                  icon: const Icon(Icons.usb_off_outlined),
                  label: const XText('Putuskan'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (usb.isEmpty)
            const EmptyState(
              icon: Icons.usb_outlined,
              text: 'Belum ada printer USB. Colok lewat kabel OTG.',
            )
          else
            for (final d in usb)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: const Icon(Icons.print_outlined, color: kGreen),
                    title: XText(
                      '${d['name']}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: XText(
                      'VID ${d['vendorId']} • PID ${d['productId']} • ${d['hasPermission'] == true ? 'Izin OK' : 'Butuh izin USB'}',
                    ),
                    trailing: FilledButton(
                      onPressed: busy
                          ? null
                          : () => _run(() async {
                              message =
                                  '${await PrinterService.call('connectUsb', {'deviceId': d['deviceId']})}';
                              await _refresh(silent: true);
                            }),
                      child: const XText('Connect'),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

// ---------- Jurnal ----------
class JurnalPage extends StatefulWidget {
  const JurnalPage({super.key, required this.store});
  final Store store;
  @override
  State<JurnalPage> createState() => _JurnalPageState();
}

class _JurnalPageState extends State<JurnalPage> {
  String filter = 'Semua';
  String selectedDate = todayIso();
  static const fields = [
    F('tanggal', 'Tanggal', type: 'date'),
    F('tipe', 'Tipe', type: 'select', options: ['Pemasukan', 'Pengeluaran']),
    F(
      'kategori',
      'Kategori',
      type: 'select',
      options: [
        'Penjualan telur',
        'Pakan',
        'Kesehatan',
        'Operasional',
        'Tenaga kerja',
        'Peralatan',
        'Lainnya',
      ],
    ),
    F('keterangan', 'Keterangan'),
    F('jumlah', 'Jumlah (Rp)', type: 'num'),
    F(
      'metode',
      'Metode',
      type: 'select',
      options: ['Tunai', 'Transfer', 'QRIS', 'Lainnya'],
    ),
  ];

  Future<void> edit(BuildContext c, [Rec? r]) async {
    final v = await showForm(
      c,
      title: r == null ? 'Tambah jurnal' : 'Ubah jurnal',
      fields: fields,
      initial: initFrom(r, fields, {'tanggal': selectedDate}),
    );
    if (v == null || !c.mounted) return;
    widget.store.upsert(
      'jurnal',
      recFrom(v, ['jumlah'], id: r?['id'] as String?),
    );
    setState(() => selectedDate = '${v['tanggal']}');
    snack(c, 'Jurnal tersimpan.');
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.store.can('jurnal')) {
      return RestrictedPage(title: 'Jurnal', role: widget.store.effectiveRole);
    }
    final s = widget.store;
    final masuk = s.jurnalPadaTotal(selectedDate, 'Pemasukan');
    final keluar = s.jurnalPadaTotal(selectedDate, 'Pengeluaran');
    var list = s.jurnalPada(selectedDate);
    if (filter != 'Semua') {
      list = list.where((e) => e['tipe'] == filter).toList();
    }
    return Scaffold(
      appBar: AppBar(title: const XText('Jurnal Keuangan')),
      bottomNavigationBar: dayBottomBar(
        date: DayNavigator(
          iso: selectedDate,
          onChanged: (v) => setState(() => selectedDate = v),
        ),
        action: SizedBox(
          height: 48,
          child: FloatingActionButton.extended(
            heroTag: null,
            onPressed: () => edit(context),
            extendedPadding: const EdgeInsets.symmetric(horizontal: 16),
            icon: const Icon(Icons.add),
            label: const XText('Jurnal'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            color: kGreen,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  XText(
                    'Selisih ${dateId(selectedDate)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  XText(
                    rp(masuk - keluar),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _sum(
                          'Pemasukan',
                          rp(masuk),
                          Icons.arrow_downward,
                        ),
                      ),
                      Expanded(
                        child: _sum(
                          'Pengeluaran',
                          rp(keluar),
                          Icons.arrow_upward,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  XText(
                    '${masuk - keluar >= 0 ? 'Laba' : 'Rugi'} ${rp((masuk - keluar).abs())} pada hari ini',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'Semua', label: XText('Semua')),
              ButtonSegment(value: 'Pemasukan', label: XText('Masuk')),
              ButtonSegment(value: 'Pengeluaran', label: XText('Keluar')),
            ],
            selected: {filter},
            onSelectionChanged: (v) => setState(() => filter = v.first),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 3.2,
            children: [
              for (final m in <(IconData, String, Widget Function())>[
                (
                  Icons.account_balance_wallet_outlined,
                  'Hutang Piutang',
                  () => HutangPage(store: s),
                ),
                (
                  Icons.price_change_outlined,
                  'Harga Telur',
                  () => HargaTelurPage(store: s),
                ),
                (
                  Icons.calculate_outlined,
                  'Kalkulator',
                  () => KalkulatorPage(store: s),
                ),
                (
                  Icons.ios_share_outlined,
                  'Ekspor & Cadangan',
                  () => EksporPage(store: s),
                ),
              ])
                OutlinedButton.icon(
                  onPressed: () => pushPage(context, s, m.$3),
                  icon: Icon(m.$1, size: 18),
                  label: XText(
                    m.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ExportDayButtons(
            onExcel: () => exportFileAction(
              context,
              name: 'xerafarm-jurnal-$selectedDate.xlsx',
              mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
              bytes: exportJurnalDayXlsx(s, selectedDate),
            ),
            onPdf: () => exportFileAction(
              context,
              name: 'xerafarm-jurnal-$selectedDate.pdf',
              mime: 'application/pdf',
              bytes: exportJurnalDayPdf(s, selectedDate),
            ),
          ),
          const SizedBox(height: 16),
          if (list.isEmpty)
            EmptyState(
              icon: Icons.menu_book_outlined,
              text: 'Belum ada catatan jurnal pada ${dateId(selectedDate)}.',
            )
          else
            for (final e in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                    leading: CircleAvatar(
                      backgroundColor:
                          (e['tipe'] == 'Pemasukan' ? kGreen : kRed).withValues(
                            alpha: 0.12,
                          ),
                      child: Icon(
                        e['tipe'] == 'Pemasukan'
                            ? Icons.arrow_downward
                            : Icons.arrow_upward,
                        color: e['tipe'] == 'Pemasukan' ? kGreen : kRed,
                      ),
                    ),
                    title: XText(
                      '${e['keterangan']}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        XText(
                          '${e['kategori']} • ${e['metode']} • ${dateId('${e['tanggal']}')}',
                        ),
                        const SizedBox(height: 4),
                        XText(
                          '${e['tipe'] == 'Pemasukan' ? '+' : '-'}${rp(dv(e['jumlah']))}',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: e['tipe'] == 'Pemasukan' ? kGreen : kRed,
                          ),
                        ),
                      ],
                    ),
                    isThreeLine: true,
                    trailing: recordActions(
                      context,
                      onEdit: () => edit(context, e),
                      onDelete: () async {
                        if (await confirmDelete(
                          context,
                          'Jurnal ${e['keterangan']}',
                        )) {
                          await s.remove('jurnal', '${e['id']}');
                          if (context.mounted) snack(context, 'Data terhapus.');
                        }
                      },
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _sum(String label, String value, IconData icon) => Row(
    children: [
      Icon(icon, color: kYellow, size: 18),
      const SizedBox(width: 6),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            XText(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 11.5),
            ),
            XText(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

// ---------- Laporan ----------
class LaporanPage extends StatefulWidget {
  const LaporanPage({super.key, required this.store});
  final Store store;
  @override
  State<LaporanPage> createState() => _LaporanPageState();
}

class _LaporanPageState extends State<LaporanPage> {
  String preset = 'Semua';
  String? dari;
  String? sampai;

  void setPreset(String p) {
    setState(() {
      preset = p;
      final now = DateTime.now();
      switch (p) {
        case '7 hari':
          dari = daysAgo(6);
          sampai = todayIso();
        case '30 hari':
          dari = daysAgo(29);
          sampai = todayIso();
        case 'Bulan ini':
          dari = isoOf(DateTime(now.year, now.month, 1));
          sampai = todayIso();
        case 'Semua':
          dari = null;
          sampai = null;
      }
    });
  }

  Future<void> pickDate(bool isDari) async {
    final cur =
        DateTime.tryParse((isDari ? dari : sampai) ?? '') ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: cur,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      preset = 'Kustom';
      if (isDari) {
        dari = isoOf(picked);
      } else {
        sampai = isoOf(picked);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.store.can('laporan')) {
      return RestrictedPage(title: 'Laporan', role: widget.store.effectiveRole);
    }
    final s = widget.store;
    bool inRange(Rec e) => s.dalamRentang('${e['tanggal']}', dari, sampai);
    final prod = s.produksiUrut.where(inRange).toList();
    final last7 = prod.length <= 7 ? prod : prod.sublist(prod.length - 7);
    final avgHdp = prod.isEmpty
        ? 0.0
        : prod.fold(0.0, (a, e) => a + s.hdpOf(e)) / prod.length;
    final avgFcr = prod.isEmpty
        ? 0.0
        : prod.fold(0.0, (a, e) => a + s.fcrOf(e)) / prod.length;
    final totalTelurKg = prod.fold(0.0, (a, e) => a + dv(e['telurKg']));
    final totalPakan = prod.fold(0.0, (a, e) => a + dv(e['pakanKg']));
    final penjualan = s.of('penjualan').where(inRange).toList();
    final totalPenjualan = penjualan.fold(0.0, (a, e) => a + totalJual(e));
    final stok = s.ringkasanStok(dari: dari, sampai: sampai);
    final totalNilaiSisa = stok.fold(0.0, (a, g) => a + dv(g['nilaiSisa']));
    final totalNilaiMasuk = stok.fold(0.0, (a, g) => a + dv(g['nilaiMasuk']));
    final totalNilaiKeluar = stok.fold(0.0, (a, g) => a + dv(g['nilaiKeluar']));
    final jurnal = s.ringkasanJurnal(dari: dari, sampai: sampai);
    final jurnalPeriode = s.of('jurnal').where(inRange).toList();
    final kategori = <String, double>{};
    for (final e in jurnalPeriode) {
      final k = '${e['tipe']} - ${e['kategori']}';
      kategori[k] = (kategori[k] ?? 0) + dv(e['jumlah']);
    }
    final metode = <String, double>{};
    for (final e in jurnalPeriode) {
      final k = '${e['metode']}';
      final signed = e['tipe'] == 'Pemasukan'
          ? dv(e['jumlah'])
          : -dv(e['jumlah']);
      metode[k] = (metode[k] ?? 0) + signed;
    }

    Widget stat(String label, String value) => Expanded(
      child: Column(
        children: [
          XText(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: kGreenDark,
            ),
          ),
          const SizedBox(height: 2),
          XText(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: kMuted),
          ),
        ],
      ),
    );
    Widget row(String label, String value, {bool bold = false, Color? color}) =>
        ListTile(
          dense: true,
          title: XText(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
          trailing: XText(
            value,
            style: TextStyle(fontWeight: FontWeight.w900, color: color ?? kInk),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const XText('Laporan Lengkap'),
        actions: [
          IconButton(
            tooltip: tx('Ekspor & cadangan'),
            icon: const Icon(Icons.ios_share_outlined),
            onPressed: () => pushPage(context, s, () => EksporPage(store: s)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const XText(
            'Filter tanggal',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: kInk,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in [
                'Semua',
                '7 hari',
                '30 hari',
                'Bulan ini',
                'Kustom',
              ])
                ChoiceChip(
                  label: XText(p),
                  selected: preset == p,
                  selectedColor: kYellow.withValues(alpha: 0.45),
                  onSelected: (_) =>
                      p == 'Kustom' ? pickDate(true) : setPreset(p),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => pickDate(true),
                  icon: const Icon(Icons.calendar_month_outlined, size: 18),
                  label: XText('Dari: ${dari == null ? 'awal' : dateId(dari)}'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => pickDate(false),
                  icon: const Icon(Icons.calendar_month_outlined, size: 18),
                  label: XText(
                    'Sampai: ${sampai == null ? 'akhir' : dateId(sampai)}',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => exportFileAction(
                    context,
                    name:
                        'xerafarm-laporan-${dari ?? 'semua'}-sd-${sampai ?? 'akhir'}.xlsx',
                    mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                    bytes: exportXlsx(s, dari: dari, sampai: sampai),
                  ),
                  icon: const Icon(Icons.table_chart_outlined, size: 18),
                  label: const XText('Excel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    final csv = exportCsv(s, dari: dari, sampai: sampai);
                    exportFileAction(
                      context,
                      name:
                          'xerafarm-laporan-${dari ?? 'semua'}-sd-${sampai ?? 'akhir'}.csv',
                      mime: 'text/csv',
                      bytes: utf8.encode(csv),
                      text: csv,
                    );
                  },
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const XText('CSV'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => exportFileAction(
                    context,
                    name:
                        'xerafarm-laporan-${dari ?? 'semua'}-sd-${sampai ?? 'akhir'}.pdf',
                    mime: 'application/pdf',
                    bytes: exportPdf(s, dari: dari, sampai: sampai),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const XText('PDF'),
                ),
              ),
            ],
          ),
          const SectionTitle('Produksi pada periode'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      stat('Rata-rata HDP', '${dec(avgHdp)}%'),
                      stat('Rata-rata FCR', dec(avgFcr, 2)),
                      stat('Total telur', '${dec(totalTelurKg, 0)} kg'),
                      stat('Total pakan', '${dec(totalPakan, 0)} kg'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  BarRows(
                    labels: last7
                        .map(
                          (e) =>
                              '${DateTime.tryParse('${e['tanggal']}')?.day ?? ''}',
                        )
                        .toList(),
                    values: last7.map((e) => dv(e['telurButir'])).toList(),
                  ),
                  const XText(
                    'Telur per catatan terakhir (butir)',
                    style: TextStyle(fontSize: 11.5, color: kMuted),
                  ),
                ],
              ),
            ),
          ),
          const SectionTitle('Gudang: stok masuk, keluar, sisa, nilai'),
          Card(
            child: Column(
              children: [
                if (stok.isEmpty)
                  const ListTile(title: XText('Belum ada barang di gudang.')),
                for (final g in stok)
                  ListTile(
                    title: XText(
                      '${g['nama']}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: XText(
                      'Masuk ${groupNum(dv(g['masuk']))} - keluar ${groupNum(dv(g['keluar']))} - sisa ${groupNum(dv(g['sisa']))} ${g['satuan']}\n'
                      'Nilai masuk ${rp(dv(g['nilaiMasuk']))} - nilai keluar ${rp(dv(g['nilaiKeluar']))}',
                    ),
                    isThreeLine: true,
                    trailing: XText(
                      rp(dv(g['nilaiSisa'])),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: kGreenDark,
                      ),
                    ),
                  ),
                const Divider(height: 1),
                row('Total nilai stok masuk (periode)', rp(totalNilaiMasuk)),
                row('Total nilai stok keluar (periode)', rp(totalNilaiKeluar)),
                row(
                  'Total nilai sisa stok',
                  rp(totalNilaiSisa),
                  bold: true,
                  color: kGreenDark,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () =>
                pushPage(context, s, () => MutasiStokPage(store: s)),
            icon: const Icon(Icons.swap_vert_outlined),
            label: const XText('Lihat dan catat mutasi stok'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          ),
          const SectionTitle('Jurnal: pemasukan, pengeluaran, laba rugi'),
          Card(
            child: Column(
              children: [
                row('Pemasukan', rp(jurnal['pemasukan']!), color: kGreen),
                row('Pengeluaran', rp(jurnal['pengeluaran']!), color: kRed),
                const Divider(height: 1),
                row(
                  jurnal['labaRugi']! >= 0 ? 'Laba' : 'Rugi',
                  rp(jurnal['labaRugi']!),
                  bold: true,
                  color: jurnal['labaRugi']! >= 0 ? kGreen : kRed,
                ),
                row('Total penjualan (POS) periode', rp(totalPenjualan)),
                if (kategori.isNotEmpty) const Divider(height: 1),
                for (final e in kategori.entries) row(e.key, rp(e.value)),
              ],
            ),
          ),
          const SectionTitle('Arus kas'),
          Card(
            child: Column(
              children: [
                row('Saldo awal periode', rp(jurnal['saldoAwal']!)),
                row(
                  'Arus kas masuk',
                  rp(jurnal['arusKasMasuk']!),
                  color: kGreen,
                ),
                row(
                  'Arus kas keluar',
                  rp(jurnal['arusKasKeluar']!),
                  color: kRed,
                ),
                row(
                  'Arus kas neto',
                  rp(jurnal['arusKasNeto']!),
                  bold: true,
                  color: jurnal['arusKasNeto']! >= 0 ? kGreen : kRed,
                ),
                const Divider(height: 1),
                row(
                  'Saldo akhir periode',
                  rp(jurnal['saldoAkhir']!),
                  bold: true,
                  color: kGreenDark,
                ),
                if (metode.isNotEmpty) const Divider(height: 1),
                for (final e in metode.entries)
                  row(
                    'Neto via ${e.key}',
                    rp(e.value),
                    color: e.value >= 0 ? kGreen : kRed,
                  ),
              ],
            ),
          ),
          const SectionTitle('Hutang piutang'),
          Card(
            child: Column(
              children: [
                row('Piutang belum lunas', rp(s.totalBelumLunas('Piutang'))),
                row('Hutang belum lunas', rp(s.totalBelumLunas('Hutang'))),
              ],
            ),
          ),
          const SectionTitle('Kesimpulan cepat'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: XText(
                prod.isEmpty
                    ? 'Tidak ada catatan produksi pada periode ini. Ubah filter tanggal atau catat produksi harian.'
                    : 'HDP rata-rata ${dec(avgHdp)}% ${avgHdp >= 85
                              ? 'tergolong sangat baik'
                              : avgHdp >= 75
                              ? 'tergolong baik'
                              : 'perlu ditingkatkan'}. '
                          'FCR rata-rata ${dec(avgFcr, 2)} ${avgFcr <= 2.2 ? 'efisien untuk ayam petelur' : 'cukup tinggi, periksa kualitas pakan dan kesehatan ayam'}. '
                          '${jurnal['labaRugi']! >= 0 ? 'Periode ini laba ${rp(jurnal['labaRugi']!)}.' : 'Periode ini rugi ${rp(jurnal['labaRugi']!.abs())}.'} '
                          '${s.stokMenipis.isEmpty ? 'Stok gudang aman.' : 'Ada ${s.stokMenipis.length} barang menipis di gudang, segera pesan ulang.'}',
                style: const TextStyle(height: 1.5, color: kInk),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MutasiStokPage extends StatelessWidget {
  const MutasiStokPage({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) {
    if (!store.can('mutasi')) {
      return RestrictedPage(title: 'Mutasi Stok', role: store.effectiveRole);
    }
    final s = store;
    final barangNames = s.of('gudang').map((e) => '${e['nama']}').toList();
    final stok = s.ringkasanStok();
    final list = CrudList(
      store: s,
      col: 'stokMutasi',
      addLabel: 'mutasi stok',
      icon: Icons.swap_vert_outlined,
      emptyText: 'Belum ada mutasi stok. Catat stok masuk atau keluar.',
      fields: [
        const F('tanggal', 'Tanggal', type: 'date'),
        F(
          'barang',
          'Barang',
          type: 'select',
          options: barangNames.isEmpty ? ['Belum ada barang'] : barangNames,
        ),
        const F('jenis', 'Jenis', type: 'select', options: ['Masuk', 'Keluar']),
        const F('jumlah', 'Jumlah', type: 'num'),
        const F(
          'satuan',
          'Satuan',
          type: 'select',
          options: [
            'kg',
            'karung',
            'ikat',
            'botol',
            'liter',
            'pcs',
            'tray',
            'dus',
          ],
        ),
        const F('hargaSatuan', 'Harga per satuan (Rp)', type: 'num'),
        const F('keterangan', 'Keterangan'),
      ],
      numKeys: const ['jumlah', 'hargaSatuan'],
      defaults: {'tanggal': todayIso(), 'hargaSatuan': '0'},
      sortKey: 'tanggal',
      titleOf: (e) => '${e['jenis']} - ${e['barang']}',
      subtitleOf: (e) =>
          '${dateId('${e['tanggal']}')} - ${groupNum(dv(e['jumlah']))} ${e['satuan']} - nilai ${rp(dv(e['jumlah']) * dv(e['hargaSatuan']))}'
          '${'${e['keterangan'] ?? e['catatan'] ?? ''}'.isEmpty ? '' : '\n${e['keterangan'] ?? e['catatan']}'}',
      chipOf: (e) =>
          ('${e['jenis']}', '${e['jenis']}' == 'Masuk' ? kGreen : kRed),
      afterSave: (oldRec, newRec) {
        if (oldRec != null) s.applyMutasi(oldRec, -1);
        s.applyMutasi(newRec, 1);
      },
      afterDelete: (rec) => s.applyMutasi(rec, -1),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const XText(
            'Mutasi yang dicatat di sini langsung mengubah sisa stok di Gudang. Mengubah atau menghapus mutasi akan membalik pengaruhnya.',
            style: TextStyle(color: kMuted, height: 1.45),
          ),
          const SizedBox(height: 12),
          Card(
            color: kGreen,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const XText(
                    'Total nilai sisa stok',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  XText(
                    rp(stok.fold(0.0, (a, g) => a + dv(g['nilaiSisa']))),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  XText(
                    'Masuk ${rp(stok.fold(0.0, (a, g) => a + dv(g['nilaiMasuk'])))} - keluar ${rp(stok.fold(0.0, (a, g) => a + dv(g['nilaiKeluar'])))} (semua tanggal)',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SectionTitle('Riwayat mutasi'),
        ],
      ),
    );
    return CrudPage(
      title: 'Mutasi Stok Gudang',
      fabLabel: 'Mutasi',
      list: list,
    );
  }
}

// ---------- AI ----------
String localAiAnswer(Store s, String qRaw) {
  final q = qRaw.toLowerCase();
  final last = s.produksiTerakhir;
  final hdp = dec(s.hdpOf(last));
  final fcr = dec(s.fcrOf(last), 2);
  if (q.contains('hdp') || q.contains('produksi') || q.contains('telur')) {
    return 'Produksi terakhir ${last == null ? 'belum tercatat' : '${groupNum(dv(last['telurButir']))} butir (${dec(dv(last['telurKg']))} kg)'} dengan HDP $hdp%. '
        'HDP di atas 85% sangat baik, 75-85% baik. Untuk menaikkan HDP: pastikan pakan 110-120 g/ekor/hari, air bersih selalu tersedia, pencahayaan 16 jam, dan kurangi stres (panas, suara bising, kepadatan).';
  }
  if (q.contains('fcr') || q.contains('pakan')) {
    return 'FCR terakhir Anda $fcr (target ayam petelur sekitar 2,0-2,2). '
        'FCR tinggi biasanya karena pakan tumpah, kualitas pakan turun, cacingan, atau ayam terlalu tua. '
        'Cek tempat pakan agar tidak tumpah, timbang sisa pakan tiap hari, dan lakukan obat cacing berkala.';
  }
  if (q.contains('stok') || q.contains('gudang')) {
    if (s.stokMenipis.isEmpty) {
      return 'Stok gudang aman, tidak ada barang di bawah stok minimum.';
    }
    final items = s.stokMenipis
        .map(
          (e) =>
              '${e['nama']} (sisa ${groupNum(dv(e['stok']))} ${e['satuan']})',
        )
        .join(', ');
    return 'Barang yang menipis: $items. Segera pesan ulang agar operasional tidak terganggu, terutama pakan dan kemasan telur.';
  }
  if (q.contains('vaksin') ||
      q.contains('sakit') ||
      q.contains('sehat') ||
      q.contains('obat')) {
    final jadwal = [...s.of('kesehatan')]
      ..sort(
        (a, b) => '${a['jadwalBerikut']}'.compareTo('${b['jadwalBerikut']}'),
      );
    final next = jadwal.isEmpty
        ? 'belum ada jadwal tercatat'
        : '${jadwal.first['nama']} pada ${dateId('${jadwal.first['jadwalBerikut']}')}';
    return 'Jadwal kesehatan terdekat: $next. Program dasar layer: ND-IB booster tiap 6-8 minggu, AI sesuai daerah, obat cacing tiap 2-3 bulan, vitamin saat cuaca ekstrem atau setelah vaksin. Ayam sakit pisahkan segera dan catat gejalanya.';
  }
  if (q.contains('jual') ||
      q.contains('harga') ||
      q.contains('untung') ||
      q.contains('keuangan') ||
      q.contains('saldo')) {
    return 'Penjualan hari ini ${rp(s.penjualanHariIni())}. Saldo jurnal ${rp(s.jurnalTotal('Pemasukan') - s.jurnalTotal('Pengeluaran'))} '
        '(masuk ${rp(s.jurnalTotal('Pemasukan'))}, keluar ${rp(s.jurnalTotal('Pengeluaran'))}). '
        'Biaya terbesar peternakan telur biasanya pakan (60-70% biaya), jadi kendalikan FCR untuk menjaga keuntungan.';
  }
  if (q.contains('populasi') || q.contains('ayam') || q.contains('kandang')) {
    return 'Populasi saat ini ${groupNum(s.populasi)} ekor di ${s.of('kandang').length} kandang. '
        'Kepadatan baterai ideal 1 ekor per 450-550 cm persegi. Catat kematian harian di menu Produksi agar populasi selalu akurat.';
  }
  return 'Saya asisten lokal XeraFarm. Data Anda saat ini: populasi ${groupNum(s.populasi)} ekor, HDP terakhir $hdp%, FCR $fcr, penjualan hari ini ${rp(s.penjualanHariIni())}. '
      'Tanyakan soal HDP, FCR, pakan, stok gudang, vaksin, atau keuangan. Untuk jawaban AI penuh, isi API key Anda sendiri di menu Akun.';
}

Future<String> askAi(Store s, String question) async {
  final key = '${s.db.ai['apiKey'] ?? ''}'.trim();
  if (key.isEmpty) return localAiAnswer(s, question);
  final base = '${s.db.ai['baseUrl'] ?? 'https://api.openai.com/v1'}'
      .trim()
      .replaceAll(RegExp(r'/$'), '');
  final model = '${s.db.ai['model'] ?? 'gpt-4o-mini'}'.trim();
  try {
    final res = await http
        .post(
          Uri.parse('$base/chat/completions'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $key',
          },
          body: jsonEncode({
            'model': model.isEmpty ? 'gpt-4o-mini' : model,
            'messages': [
              {
                'role': 'system',
                'content':
                    'Anda asisten peternakan ayam petelur berbahasa Indonesia. Jawab singkat dan praktis. '
                    'Data peternakan pengguna: populasi ${s.populasi} ekor, HDP terakhir ${dec(s.hdpOf(s.produksiTerakhir))}%, '
                    'FCR ${dec(s.fcrOf(s.produksiTerakhir), 2)}, penjualan hari ini ${rp(s.penjualanHariIni())}, '
                    'stok menipis: ${s.stokMenipis.map((e) => e['nama']).join(', ')}.',
              },
              {'role': 'user', 'content': question},
            ],
          }),
        )
        .timeout(const Duration(seconds: 45));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final content =
          (((j['choices'] as List?)?.first as Map?)?['message']
              as Map?)?['content'];
      if (content is String && content.trim().isNotEmpty) return content.trim();
    }
    return 'API AI merespons ${res.statusCode}. Berikut jawaban lokal:\n\n${localAiAnswer(s, question)}';
  } catch (e) {
    return 'Gagal menghubungi API AI ($e). Berikut jawaban lokal:\n\n${localAiAnswer(s, question)}';
  }
}

class AiPage extends StatefulWidget {
  const AiPage({super.key, required this.store, this.embedded = false});
  final Store store;
  final bool embedded;
  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final msgs = <(bool, String)>[]; // (dariUser, teks)
  bool busy = false;

  @override
  void initState() {
    super.initState();
    msgs.add((
      false,
      'Halo, saya asisten XeraFarm. Tanyakan soal HDP, FCR, pakan, stok, vaksin, atau keuangan peternakan Anda.',
    ));
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> send([String? preset]) async {
    final q = (preset ?? input.text).trim();
    if (q.isEmpty || busy) return;
    setState(() {
      msgs.add((true, q));
      busy = true;
      input.clear();
    });
    _toBottom();
    final ans = await askAi(widget.store, q);
    if (!mounted) return;
    setState(() {
      msgs.add((false, ans));
      busy = false;
    });
    _toBottom();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasKey = '${widget.store.db.ai['apiKey'] ?? ''}'.trim().isNotEmpty;
    const saran = [
      'Bagaimana HDP saya?',
      'FCR saya bagus?',
      'Stok apa yang menipis?',
      'Jadwal vaksin berikutnya?',
      'Keuangan peternakan saya?',
    ];
    final content = Column(
      children: [
        Container(
          width: double.infinity,
          color: kYellow.withValues(alpha: 0.22),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: XText(
            hasKey
                ? 'Mode AI online aktif (model ${widget.store.db.ai['model']}).'
                : 'Mode lokal aktif. Isi API key sendiri di Akun untuk AI online.',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: kInk,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: scroll,
            padding: const EdgeInsets.all(16),
            itemCount: msgs.length + (busy ? 1 : 0),
            itemBuilder: (_, i) {
              if (i == msgs.length) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: kGreen,
                        ),
                      ),
                      SizedBox(width: 10),
                      XText(
                        'AI sedang menjawab...',
                        style: TextStyle(color: kMuted),
                      ),
                    ],
                  ),
                );
              }
              final m = msgs[i];
              return Align(
                alignment: m.$1 ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.82,
                  ),
                  decoration: BoxDecoration(
                    color: m.$1 ? kGreen : Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(m.$1 ? 16 : 4),
                      bottomRight: Radius.circular(m.$1 ? 4 : 16),
                    ),
                    border: m.$1
                        ? null
                        : Border.all(color: kGreen.withValues(alpha: 0.14)),
                  ),
                  child: SelectableText(
                    m.$1 ? m.$2 : tx(m.$2),
                    style: TextStyle(
                      height: 1.45,
                      color: m.$1 ? Colors.white : kInk,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final q in saran)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(label: XText(q), onPressed: () => send(q)),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: input,
                  decoration: InputDecoration(
                    hintText: tx('Tulis pertanyaan...'),
                  ),
                  onSubmitted: (_) => send(),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                onPressed: busy ? null : () => send(),
                icon: const Icon(Icons.send),
                style: IconButton.styleFrom(
                  backgroundColor: kYellow,
                  foregroundColor: kInk,
                  minimumSize: const Size(52, 52),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (widget.embedded) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
            child: Row(
              children: [
                const Expanded(
                  child: XText(
                    'Tanya AI',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: kInk,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: tx('Pengaturan AI'),
                  onPressed: () => showAiSettings(context, widget.store),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: tx('Tutup'),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(child: content),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const XText('Tanya AI'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: tx('Pengaturan AI'),
            onPressed: () => showAiSettings(context, widget.store),
          ),
        ],
      ),
      body: content,
    );
  }
}

Future<void> showAiSettings(BuildContext c, Store s) async {
  final base = TextEditingController(
    text: '${s.db.ai['baseUrl'] ?? 'https://api.openai.com/v1'}',
  );
  final model = TextEditingController(
    text: '${s.db.ai['model'] ?? 'gpt-4o-mini'}',
  );
  final key = TextEditingController(text: '${s.db.ai['apiKey'] ?? ''}');
  await showModalBottomSheet<void>(
    context: c,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.of(ctx).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const XText(
              'Pengaturan AI',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: kInk,
              ),
            ),
            const SizedBox(height: 6),
            const XText(
              'Gunakan API key Anda sendiri dari penyedia yang kompatibel dengan OpenAI (OpenAI, OpenRouter, Groq, dan sejenisnya). Key hanya disimpan di perangkat ini.',
              style: TextStyle(color: kMuted, height: 1.45),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: base,
              decoration: InputDecoration(
                labelText: tx('Base URL'),
                hintText: tx('https://api.openai.com/v1'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: model,
              decoration: InputDecoration(
                labelText: tx('Model'),
                hintText: tx('gpt-4o-mini'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: key,
              obscureText: true,
              decoration: InputDecoration(
                labelText: tx('API key (kosongkan untuk mode lokal)'),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () {
                s.db.ai = {
                  'baseUrl': base.text.trim(),
                  'model': model.text.trim(),
                  'apiKey': key.text.trim(),
                };
                s.save();
                Navigator.pop(ctx);
                snack(c, 'Pengaturan AI tersimpan.');
              },
              child: const XText('Simpan pengaturan AI'),
            ),
          ],
        ),
      ),
    ),
  );
}

// ---------- Akun ----------

Widget accountTile(
  IconData icon,
  String title,
  String subtitle,
  VoidCallback onTap, {
  Color color = kGreen,
}) => ListTile(
  leading: CircleAvatar(
    backgroundColor: color.withValues(alpha: 0.12),
    child: Icon(icon, color: color, size: 21),
  ),
  title: XText(title, style: const TextStyle(fontWeight: FontWeight.w800)),
  subtitle: XText(subtitle),
  trailing: const Icon(Icons.chevron_right, color: kMuted),
  onTap: onTap,
);

Future<void> showInfoDialog(BuildContext c, String title, String body) =>
    showDialog<void>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: XText(title),
        content: SingleChildScrollView(
          child: XText(body, style: const TextStyle(height: 1.5)),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const XText('Tutup'),
          ),
        ],
      ),
    );

class _AkunMenu {
  const _AkunMenu(
    this.icon,
    this.title,
    this.subtitle,
    this.onTap, {
    this.color = kGreen,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color color;
}

class AkunPage extends StatelessWidget {
  const AkunPage({super.key, required this.store});
  final Store store;
  static const farmFields = [
    F('nama', 'Nama peternakan'),
    F('pemilik', 'Nama pemilik'),
    F('lokasi', 'Lokasi'),
    F('telepon', 'Nomor telepon / WhatsApp'),
  ];

  Future<void> editFarm(BuildContext c, [Rec? r]) async {
    final v = await showForm(
      c,
      title: r == null ? 'Tambah peternakan' : 'Ubah peternakan',
      fields: farmFields,
      initial: initFrom(r, farmFields),
    );
    if (v == null || !c.mounted) return;
    if (r == null) {
      final f = {'id': newId(), ...v};
      store.db.farms.add(f);
      store.db.activeFarmId = '${f['id']}';
    } else {
      final i = store.db.farms.indexWhere((e) => e['id'] == r['id']);
      if (i >= 0) store.db.farms[i] = {'id': r['id'], ...v};
    }
    store.save();
    snack(c, 'Peternakan tersimpan.');
  }

  Widget _group(String title, List<_AkunMenu> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 7),
          child: XText(
            title,
            style: const TextStyle(
              color: kGreenDark,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                InkWell(
                  onTap: items[i].onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: items[i].color.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            items[i].icon,
                            color: items[i].color,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              XText(
                                items[i].title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 1),
                              XText(
                                items[i].subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: kMuted,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: kMuted,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
                if (i != items.length - 1)
                  const Divider(height: 1, indent: 64, endIndent: 14),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _choice(BuildContext c, String title, List<_AkunMenu> items) =>
      showModalBottomSheet<void>(
        context: c,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: XText(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _group('', items),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = store;
    final farm = s.db.farm;

    Future<void> editProfile() async {
      final nameC = TextEditingController(text: '${s.user?['name'] ?? ''}');
      final farmC = TextEditingController(
        text: '${s.user?['farmName'] ?? farm['nama']}',
      );
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const XText('Profil saya'),
          content: AnimatedBuilder(
            animation: s,
            builder: (ctx, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ProfileAvatar(store: s, radius: 42),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => gantiFotoProfil(context, s),
                  icon: const Icon(Icons.photo_camera_outlined, size: 19),
                  label: const XText('Ganti foto profil'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameC,
                  decoration: InputDecoration(labelText: tx('Nama lengkap')),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: farmC,
                  decoration: InputDecoration(labelText: tx('Nama peternakan')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const XText('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const XText('Simpan'),
            ),
          ],
        ),
      );
      if (ok == true && context.mounted) {
        s.updateProfile(nameC.text, farmC.text);
        snack(context, 'Profil tersimpan.');
      }
    }

    Future<void> settings() => showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const XText('Pengaturan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.language_outlined, color: kGreen),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: XText(
                        'Bahasa',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 12),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        padding: WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 14),
                        ),
                      ),
                      segments: const [
                        ButtonSegment(value: 'id', label: XText('ID')),
                        ButtonSegment(value: 'en', label: XText('EN')),
                      ],
                      selected: {s.lang},
                      onSelectionChanged: (v) {
                        s.setLang(v.first);
                        setLocal(() {});
                      },
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.dark_mode_outlined, color: kGreen),
                title: const XText('Mode gelap'),
                value: s.darkMode,
                onChanged: (v) {
                  s.setDark(v);
                  setLocal(() {});
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.blur_on_outlined, color: kGreen),
                title: const XText('Tema'),
                subtitle: const XText('Liquid Glass blur transparan'),
              ),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    avatar: const Icon(Icons.view_agenda_outlined, size: 18),
                    label: const XText('Klasik'),
                    selected: s.themeStyle == 'klasik',
                    onSelected: (_) {
                      s.setThemeStyle('klasik');
                      setLocal(() {});
                    },
                  ),
                  ChoiceChip(
                    avatar: const Icon(Icons.water_drop_outlined, size: 18),
                    label: const XText('Liquid Glass'),
                    selected: s.themeStyle == 'liquid',
                    onSelected: (_) {
                      s.setThemeStyle('liquid');
                      setLocal(() {});
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.notifications_active_outlined,
                  color: kGreen,
                ),
                title: const XText('Notifikasi pengingat'),
                subtitle: const XText('Vaksin dan stok menipis'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(ctx);
                  pushPage(context, s, () => NotificationsPage(store: s));
                },
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const XText('Selesai'),
            ),
          ],
        ),
      ),
    );

    Future<void> roleMenu() => showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const XText('Peran saya'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  RoleBadge(s.effectiveRole),
                  const SizedBox(width: 8),
                  Expanded(child: XText(roleLabel(s.role))),
                ],
              ),
              if (roleRank(s.role) >= 2) ...[
                const SizedBox(height: 16),
                const XText(
                  'Lihat sebagai peran',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const XText(
                  'Hanya membatasi tampilan Anda sendiri.',
                  style: TextStyle(color: kMuted, fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: XText(roleLabel(s.role)),
                      selected: s.previewRole == null,
                      onSelected: (_) {
                        s.setPreviewRole(null);
                        setLocal(() {});
                      },
                    ),
                    for (final r in const ['admin', 'kasir', 'kandang'])
                      if (roleRank(r) < roleRank(s.role))
                        ChoiceChip(
                          label: XText(roleLabel(r)),
                          selected: s.previewRole == r,
                          onSelected: (_) {
                            s.setPreviewRole(r);
                            setLocal(() {});
                          },
                        ),
                  ],
                ),
              ],
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const XText('Selesai'),
            ),
          ],
        ),
      ),
    );

    Future<void> password() async {
      final oldC = TextEditingController();
      final newC = TextEditingController();
      final confC = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const XText('Ganti kata sandi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: oldC,
                obscureText: true,
                decoration: InputDecoration(labelText: tx('Kata sandi lama')),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newC,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: tx('Kata sandi baru (min. 6 karakter)'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confC,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: tx('Ulangi kata sandi baru'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const XText('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const XText('Simpan'),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      if (newC.text != confC.text) {
        snack(context, 'Kata sandi baru tidak sama.');
        return;
      }
      snack(
        context,
        s.changePassword(oldC.text, newC.text) ??
            'Kata sandi berhasil diganti.',
      );
    }

    Future<void> privacy() async {
      final act = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const XText('Privasi & akun'),
          content: const SingleChildScrollView(
            child: XText(
              'Akun, kata sandi ter-hash, dan data peternakan tersimpan lokal di perangkat ini, bukan di server XeraFarm.\n\nTanya AI mode lokal tidak mengirim data. AI online hanya berjalan bila Anda mengisi API key sendiri.\n\nCadangkan data lewat Data & AI sebelum menghapus akun.',
              style: TextStyle(height: 1.5),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const XText('Tutup'),
            ),
            if (roleCan(s.role, 'hapusAkun'))
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'hapus'),
                child: const XText('Hapus akun', style: TextStyle(color: kRed)),
              ),
          ],
        ),
      );
      if (act == 'hapus' &&
          context.mounted &&
          await confirmDelete(
            context,
            'Akun ${s.user?['email']} di perangkat ini',
          )) {
        s.deleteAccount();
      }
    }

    Future<void> logout({bool all = false}) async {
      if (all && !s.isPrimaryDevice) {
        snack(context, kPrimaryOnlyMsg);
        return;
      }
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: XText(
            all ? 'Keluar semua perangkat?' : 'Keluar dari XeraFarm?',
          ),
          content: XText(
            all
                ? 'Semua perangkat yang masuk ke akun server akan dikeluarkan, dan sesi di perangkat ini diakhiri.'
                : 'Data peternakan tetap tersimpan di perangkat ini.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const XText('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: XText(all ? 'Keluar semua' : 'Keluar'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      if (all) {
        final dev = DeviceServer();
        await dev.load();
        await dev.logoutAllServer();
        s.logoutAll();
      } else {
        s.logout();
      }
    }

    Future<void> businessForm() async {
      final biz = s.user?['business'] is Map
          ? Map<String, dynamic>.from(s.user!['business'] as Map)
          : <String, dynamic>{};
      final v = await showForm(
        context,
        title: 'Daftar XeraFarm Bisnis',
        fields: const [
          F('namaUsaha', 'Nama usaha / peternakan'),
          F('penanggungJawab', 'Penanggung jawab'),
          F('whatsapp', 'Nomor WhatsApp'),
          F('jumlahKandang', 'Jumlah kandang'),
          F('kebutuhan', 'Kebutuhan utama'),
        ],
        initial: {
          for (final k in [
            'namaUsaha',
            'penanggungJawab',
            'whatsapp',
            'jumlahKandang',
            'kebutuhan',
          ])
            k: '${biz[k] ?? ''}',
        },
      );
      if (v == null || !context.mounted) return;
      s.saveAccountField('business', {
        ...v,
        'status': 'Terdaftar lokal, menunggu server bisnis',
        'tanggal': todayIso(),
      });
      snack(
        context,
        'Pendaftaran bisnis tersimpan lokal. Server bisnis belum aktif, jadi belum terkirim.',
      );
    }

    Future<void> acceptInvite() async {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const XText('Kode undangan'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: tx('Kode undangan'),
              hintText: tx('XF-XXXXXX-XXXXXX'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const XText('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const XText('Terima undangan'),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      var err = s.acceptInvite(ctrl.text);
      if (err != null && err.contains('tidak ditemukan')) {
        final server = DeviceServer();
        await server.load();
        if (server.signedIn)
          err = await server.acceptInviteServer(s, ctrl.text);
      }
      if (context.mounted) {
        snack(
          context,
          err ?? 'Undangan diterima. Peran Anda sekarang ${roleLabel(s.role)}.',
        );
      }
    }

    Future<void> csWa() async {
      const url = 'https://wa.me/6282260667890?text=Halo%20XeraFarm';
      try {
        await _fileChannel.invokeMethod<bool>('openUrl', {'url': url});
      } on MissingPluginException {
        await Clipboard.setData(const ClipboardData(text: url));
        if (context.mounted) snack(context, 'Tautan WhatsApp tersalin: $url');
      } on PlatformException catch (e) {
        await Clipboard.setData(const ClipboardData(text: url));
        if (context.mounted) {
          snack(
            context,
            'WhatsApp tidak bisa dibuka (${e.message ?? e.code}). Tautan tersalin.',
          );
        }
      }
    }

    final profil = <_AkunMenu>[
      _AkunMenu(
        Icons.person_outline,
        'Profil saya',
        '${s.user?['email'] ?? '-'}',
        editProfile,
      ),
      if (s.isOwnerAdmin)
        _AkunMenu(
          Icons.agriculture_outlined,
          'Peternakan saya',
          '${farm['nama']} • ${farm['lokasi']}',
          () => pushPage(
            context,
            s,
            () => _FarmsPage(store: s, editFarm: editFarm),
          ),
        ),
      _AkunMenu(
        Icons.badge_outlined,
        'Peran saya',
        s.previewRole == null
            ? roleLabel(s.role)
            : 'Pratinjau ${roleLabel(s.previewRole)}',
        roleMenu,
      ),
      _AkunMenu(
        Icons.settings_outlined,
        'Pengaturan',
        'Bahasa, tema, mode gelap, notifikasi',
        settings,
      ),
    ];

    final keamanan = <_AkunMenu>[
      _AkunMenu(
        Icons.lock_reset_outlined,
        'Ganti kata sandi',
        'Perbarui kata sandi akun',
        password,
      ),
      if (s.isOwnerAdmin)
        _AkunMenu(
          Icons.devices_outlined,
          'Perangkat yang masuk',
          'Lihat dan keluarkan perangkat',
          () => pushPage(context, s, () => DevicesPage(store: s)),
        ),
      if (s.isOwnerAdmin)
        _AkunMenu(
          Icons.privacy_tip_outlined,
          'Privasi & akun',
          'Data lokal, AI, hapus akun',
          privacy,
        ),
      if (s.isOwnerAdmin)
        _AkunMenu(
          Icons.restart_alt,
          'Reset seluruh data',
          'Kembalikan data contoh awal',
          () async {
            if (await confirmDelete(context, 'Seluruh data XeraFarm')) {
              s.db = Db.seed();
              s.save();
              if (context.mounted) snack(context, 'Data contoh dipulihkan.');
            }
          },
          color: kRed,
        ),
      if (s.isOwnerAdmin)
        _AkunMenu(
          Icons.devices_other_outlined,
          'Keluar semua perangkat',
          'Akhiri semua sesi akun',
          () => logout(all: true),
          color: kRed,
        ),
      _AkunMenu(
        Icons.logout,
        'Keluar',
        'Akhiri sesi di perangkat ini',
        () => logout(),
        color: kRed,
      ),
    ];

    final bisnis = <_AkunMenu>[
      if (s.can('invite'))
        _AkunMenu(
          Icons.group_add_outlined,
          'Anggota & undangan',
          '${s.farmMembers.where((m) => '${m['status']}' == 'active').length} anggota aktif',
          () => pushPage(context, s, () => MembersPage(store: s)),
        ),
      if (s.can('invite'))
        _AkunMenu(
          Icons.cloud_sync_outlined,
          'Sinkron Supabase',
          s.lastSyncAt == null
              ? 'Belum pernah sinkron'
              : 'Terakhir ${s.lastSyncAt}',
          () => pushPage(context, s, () => SyncPage(store: s)),
        ),
      if (s.can('invite'))
        _AkunMenu(
          Icons.workspace_premium_outlined,
          'Langganan & Bisnis',
          s.subscriptionStatus,
          () => _choice(context, 'Langganan & Bisnis', [
            _AkunMenu(
              Icons.workspace_premium_outlined,
              'Langganan Bisnis',
              s.subscriptionStatus,
              () {
                Navigator.pop(context);
                pushPage(context, s, () => SubscriptionPage(store: s));
              },
            ),
            _AkunMenu(
              Icons.business_outlined,
              'Daftar XeraFarm Bisnis',
              s.user?['business'] == null
                  ? 'Untuk tim yang lebih besar'
                  : 'Terdaftar lokal',
              () {
                Navigator.pop(context);
                businessForm();
              },
            ),
            _AkunMenu(
              Icons.card_giftcard_outlined,
              'Kode Referral',
              s.referralCode,
              () async {
                await Clipboard.setData(
                  ClipboardData(
                    text:
                        'Pakai kode referral XeraFarm saya: ${s.referralCode}',
                  ),
                );
                if (context.mounted) {
                  Navigator.pop(context);
                  snack(context, 'Kode referral tersalin.');
                }
              },
            ),
          ]),
        ),
      if (s.can('qris'))
        _AkunMenu(
          Icons.qr_code_2_outlined,
          'QRIS pembayaran',
          s.canEdit('qris') ? 'Unggah dan tampilkan QRIS' : 'Tampilkan QRIS',
          () => pushPage(context, s, () => QrisPage(store: s)),
        ),
      if (s.can('printer'))
        _AkunMenu(
          Icons.print_outlined,
          'Printer POS',
          'Bluetooth dan USB OTG',
          () => pushPage(context, s, () => PrinterPage(store: s)),
        ),
      if (s.isOwnerAdmin)
        _AkunMenu(
          Icons.storage_outlined,
          'Data & AI',
          'Ekspor, cadangan, pengaturan AI',
          () => _choice(context, 'Data & AI', [
            _AkunMenu(
              Icons.ios_share_outlined,
              'Ekspor & cadangan',
              'Excel, CSV, PDF, JSON',
              () {
                Navigator.pop(context);
                pushPage(context, s, () => EksporPage(store: s));
              },
            ),
            _AkunMenu(
              Icons.copy_all_outlined,
              'Salin data (JSON)',
              'Cadangan seluruh data',
              () async {
                await Clipboard.setData(
                  ClipboardData(text: jsonEncode(s.db.toJson())),
                );
                if (context.mounted) {
                  Navigator.pop(context);
                  snack(context, 'Data JSON tersalin ke papan klip.');
                }
              },
            ),
            _AkunMenu(
              Icons.smart_toy_outlined,
              'Pengaturan AI',
              '${s.db.ai['apiKey'] ?? ''}'.trim().isEmpty
                  ? 'Mode lokal aktif'
                  : 'AI online: ${s.db.ai['model']}',
              () {
                Navigator.pop(context);
                showAiSettings(context, s);
              },
            ),
          ]),
        ),
    ];

    final bantuan = <_AkunMenu>[
      _AkunMenu(
        Icons.support_agent_outlined,
        'Layanan Pelanggan',
        'WhatsApp 0822-6066-7890',
        csWa,
      ),
      _AkunMenu(
        Icons.mark_email_unread_outlined,
        'Terima kode undangan',
        'Gabung peternakan lain',
        acceptInvite,
      ),
      _AkunMenu(
        Icons.system_update_outlined,
        'Info pembaruan',
        'XeraFarm 1.3.9 (23)',
        () {
          showInfoDialog(
            context,
            'Info pembaruan',
            tr(
              'Versi terpasang: XeraFarm 1.3.9 (build 23)\n\nPembaruan versi ini:\n- Terjemahan Inggris lengkap semua layar\n- Dialog Pengaturan: label Bahasa satu baris\n- Tanggal dan angka mengikuti bahasa',
              'Installed version: XeraFarm 1.3.9 (build 23)\n\nWhat is new:\n- Complete English translation on all screens\n- Settings dialog: Language label on one line\n- Dates and numbers follow the language',
            ),
          );
        },
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: XText(tr('Akun', 'Account'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          Card(
            child: InkWell(
              onTap: editProfile,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    ProfileAvatar(store: s, radius: 28),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          XText(
                            '${s.user?['name'] ?? farm['pemilik']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          XText(
                            '${farm['nama']} • ${farm['lokasi']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: kMuted,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          RoleBadge(s.effectiveRole),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: kMuted),
                  ],
                ),
              ),
            ),
          ),
          _group('Profil', profil),
          _group('Keamanan', keamanan),
          _group('Bisnis', bisnis),
          _group('Bantuan', bantuan),
          const SizedBox(height: 20),
          const Center(
            child: XText(
              'XeraFarm 1.3.9 • Data tersimpan offline di perangkat ini',
              style: TextStyle(color: kMuted, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _FarmsPage extends StatelessWidget {
  const _FarmsPage({required this.store, required this.editFarm});
  final Store store;
  final Future<void> Function(BuildContext, [Rec?]) editFarm;

  @override
  Widget build(BuildContext context) {
    final s = store;
    return AnimatedBuilder(
      animation: s,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const XText('Peternakan saya')),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => editFarm(context),
          icon: const Icon(Icons.add),
          label: const XText('Tambah peternakan'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < s.db.farms.length; i++) ...[
                    Builder(
                      builder: (context) {
                        final f = s.db.farms[i];
                        return ListTile(
                          leading: Radio<String>(
                            value: '${f['id']}',
                            // ignore: deprecated_member_use
                            groupValue: s.db.activeFarmId,
                            // ignore: deprecated_member_use
                            onChanged: (v) {
                              s.db.activeFarmId = v ?? s.db.activeFarmId;
                              s.save();
                            },
                          ),
                          title: XText(
                            '${f['nama']}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: XText('${f['pemilik']} • ${f['lokasi']}'),
                          trailing: recordActions(
                            context,
                            onEdit: () => editFarm(context, f),
                            onDelete: () async {
                              if (s.db.farms.length <= 1) {
                                snack(
                                  context,
                                  'Minimal harus ada satu peternakan.',
                                );
                                return;
                              }
                              if (await confirmDelete(
                                context,
                                'Peternakan ${f['nama']} beserta datanya',
                              )) {
                                s.db.farms.removeWhere(
                                  (e) => e['id'] == f['id'],
                                );
                                for (final k in Db.keys) {
                                  s.db.cols[k]!.removeWhere(
                                    (e) => e['farmId'] == f['id'],
                                  );
                                }
                                if (s.db.activeFarmId == f['id']) {
                                  s.db.activeFarmId =
                                      '${s.db.farms.first['id']}';
                                }
                                await s.save();
                                if (context.mounted) {
                                  snack(context, 'Peternakan terhapus.');
                                }
                              }
                            },
                          ),
                          onTap: () {
                            s.db.activeFarmId = '${f['id']}';
                            s.save();
                          },
                        );
                      },
                    ),
                    if (i != s.db.farms.length - 1)
                      const Divider(height: 1, indent: 64),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- v1.2.0: ekspor, cadangan, modul baru ----------
const _fileChannel = MethodChannel('id.irfan.xerafarm/files');

Map<String, double> hitungUntungRugi({
  required double ayam,
  required double hdpPersen,
  required double beratTelurGram,
  required double hargaTelurPerKg,
  required double pakanGramPerEkor,
  required double hargaPakanPerKg,
  required double biayaLainHarian,
}) {
  final butir = ayam * hdpPersen / 100;
  final telurKg = butir * beratTelurGram / 1000;
  final pendapatan = telurKg * hargaTelurPerKg;
  final pakanKg = ayam * pakanGramPerEkor / 1000;
  final biayaPakan = pakanKg * hargaPakanPerKg;
  final totalBiaya = biayaPakan + biayaLainHarian;
  final laba = pendapatan - totalBiaya;
  return {
    'butir': butir,
    'telurKg': telurKg,
    'pendapatan': pendapatan,
    'pakanKg': pakanKg,
    'biayaPakan': biayaPakan,
    'totalBiaya': totalBiaya,
    'labaHarian': laba,
    'labaBulanan': laba * 30,
    'bepHargaTelur': telurKg == 0 ? 0 : totalBiaya / telurKg,
    'marginPersen': pendapatan == 0 ? 0 : laba / pendapatan * 100,
  };
}

const _colLabels = <String, String>{
  'kandang': 'Kandang',
  'produksi': 'Produksi',
  'kesehatan': 'Kesehatan',
  'gudang': 'Gudang',
  'penjualan': 'Penjualan',
  'produkPos': 'Produk POS',
  'jurnal': 'Jurnal',
  'jadwal': 'Jadwal vaksin dan obat',
  'hargaTelur': 'Harga telur',
  'hutang': 'Hutang piutang',
  'karyawan': 'Karyawan',
  'absensi': 'Absensi',
  'tugas': 'Tugas',
  'afkir': 'Afkir',
  'stokMutasi': 'Mutasi stok gudang',
};

List<List<String>> exportRows(Store s, {String? dari, String? sampai}) {
  final rows = <List<String>>[
    ['Laporan XeraFarm', '${s.db.farm['nama']}'],
    ['Tanggal ekspor', dateId(todayIso())],
    ['Populasi', '${s.populasi} ekor'],
    ['HDP terakhir', '${dec(s.hdpOf(s.produksiTerakhir))}%'],
    ['FCR terakhir', dec(s.fcrOf(s.produksiTerakhir), 2)],
    [
      'Saldo jurnal',
      rp(s.jurnalTotal('Pemasukan') - s.jurnalTotal('Pengeluaran')),
    ],
    ['Piutang belum lunas', rp(s.totalBelumLunas('Piutang'))],
    ['Hutang belum lunas', rp(s.totalBelumLunas('Hutang'))],
    [
      'Periode laporan',
      (dari == null && sampai == null)
          ? 'Semua tanggal'
          : '${dari ?? 'awal'} s.d. ${sampai ?? 'akhir'}',
    ],
    [],
    ['RINGKASAN GUDANG (stok masuk, keluar, sisa, nilai)'],
    [
      'Barang',
      'Kategori',
      'Masuk',
      'Keluar',
      'Sisa',
      'Satuan',
      'Nilai masuk',
      'Nilai keluar',
      'Nilai sisa',
    ],
    for (final g in s.ringkasanStok(dari: dari, sampai: sampai))
      [
        '${g['nama']}',
        '${g['kategori']}',
        '${g['masuk']}',
        '${g['keluar']}',
        '${g['sisa']}',
        '${g['satuan']}',
        rp(dv(g['nilaiMasuk'])),
        rp(dv(g['nilaiKeluar'])),
        rp(dv(g['nilaiSisa'])),
      ],
    [
      'TOTAL NILAI SISA STOK',
      '',
      '',
      '',
      '',
      '',
      '',
      '',
      rp(
        s
            .ringkasanStok(dari: dari, sampai: sampai)
            .fold(0.0, (a, g) => a + dv(g['nilaiSisa'])),
      ),
    ],
    [],
    ['RINGKASAN JURNAL (pemasukan, pengeluaran, laba rugi, arus kas)'],
    [
      'Pemasukan',
      rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['pemasukan']!),
    ],
    [
      'Pengeluaran',
      rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['pengeluaran']!),
    ],
    [
      'Laba rugi',
      rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['labaRugi']!),
    ],
    [
      'Arus kas masuk',
      rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['arusKasMasuk']!),
    ],
    [
      'Arus kas keluar',
      rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['arusKasKeluar']!),
    ],
    [
      'Arus kas neto',
      rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['arusKasNeto']!),
    ],
    [
      'Saldo awal',
      rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['saldoAwal']!),
    ],
    [
      'Saldo akhir',
      rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['saldoAkhir']!),
    ],
    [],
  ];
  const dated = {
    'produksi',
    'kesehatan',
    'penjualan',
    'jurnal',
    'jadwal',
    'hargaTelur',
    'hutang',
    'absensi',
    'tugas',
    'afkir',
    'stokMutasi',
  };
  for (final col in Db.keys) {
    final list = dated.contains(col)
        ? s
              .of(col)
              .where((e) => s.dalamRentang('${e['tanggal']}', dari, sampai))
              .toList()
        : s.of(col);
    rows.add([_colLabels[col] ?? col, '${list.length} catatan']);
    if (list.isEmpty) {
      rows.add(['(belum ada data)']);
      rows.add([]);
      continue;
    }
    final headers = <String>[];
    for (final e in list) {
      for (final k in e.keys) {
        if (k != 'farmId' && !headers.contains(k)) headers.add(k);
      }
    }
    rows.add(headers);
    for (final e in list) {
      rows.add([for (final h in headers) '${e[h] ?? ''}']);
    }
    rows.add([]);
  }
  return rows;
}

String _csvCell(String v) =>
    (v.contains(';') || v.contains('"') || v.contains('\n'))
    ? '"${v.replaceAll('"', '""')}"'
    : v;

String exportCsv(Store s, {String? dari, String? sampai}) =>
    '\ufeff${exportRows(s, dari: dari, sampai: sampai).map((r) => r.map(_csvCell).join(';')).join('\r\n')}';

String _xml(String v) => v
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

final _crcTable = () {
  final t = List<int>.filled(256, 0);
  for (var n = 0; n < 256; n++) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
    t[n] = c;
  }
  return t;
}();

int _crc32(List<int> data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

/// ZIP tanpa kompresi (stored), cukup untuk berkas XLSX sederhana.
Uint8List _zipStored(Map<String, List<int>> files) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  void u16(BytesBuilder b, int v) => b.add([v & 0xFF, (v >> 8) & 0xFF]);
  void u32(BytesBuilder b, int v) =>
      b.add([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF]);
  var offset = 0;
  files.forEach((name, data) {
    final nameBytes = utf8.encode(name);
    final crc = _crc32(data);
    final local = BytesBuilder();
    u32(local, 0x04034b50);
    u16(local, 20);
    u16(local, 0x0800);
    u16(local, 0);
    u16(local, 0);
    u16(local, 0x21);
    u32(local, crc);
    u32(local, data.length);
    u32(local, data.length);
    u16(local, nameBytes.length);
    u16(local, 0);
    local.add(nameBytes);
    local.add(data);
    final localBytes = local.toBytes();
    out.add(localBytes);
    u32(central, 0x02014b50);
    u16(central, 20);
    u16(central, 20);
    u16(central, 0x0800);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0x21);
    u32(central, crc);
    u32(central, data.length);
    u32(central, data.length);
    u16(central, nameBytes.length);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u32(central, 0);
    u32(central, offset);
    central.add(nameBytes);
    offset += localBytes.length;
  });
  final centralBytes = central.toBytes();
  out.add(centralBytes);
  u32(out, 0x06054b50);
  u16(out, 0);
  u16(out, 0);
  u16(out, files.length);
  u16(out, files.length);
  u32(out, centralBytes.length);
  u32(out, offset);
  u16(out, 0);
  return out.toBytes();
}

String _colLetter(int i) {
  var n = i + 1;
  var s = '';
  while (n > 0) {
    final r = (n - 1) % 26;
    s = String.fromCharCode(65 + r) + s;
    n = (n - 1) ~/ 26;
  }
  return s;
}

/// XLSX valid satu lembar (sel teks), dibuka Excel/Sheets.
Uint8List _xlsxFromRows(List<List<String>> rows, String sheetName) {
  final sheet = StringBuffer(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>',
  );
  for (var r = 0; r < rows.length; r++) {
    sheet.write('<row r="${r + 1}">');
    for (var c = 0; c < rows[r].length; c++) {
      sheet.write(
        '<c r="${_colLetter(c)}${r + 1}" t="inlineStr"><is><t>${_xml(rows[r][c])}</t></is></c>',
      );
    }
    sheet.write('</row>');
  }
  sheet.write('</sheetData></worksheet>');
  List<int> x(String v) => utf8.encode(v);
  return _zipStored({
    '[Content_Types].xml': x(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>',
    ),
    '_rels/.rels': x(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>',
    ),
    'xl/workbook.xml': x(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="$sheetName" sheetId="1" r:id="rId1"/></sheets></workbook>',
    ),
    'xl/_rels/workbook.xml.rels': x(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>',
    ),
    'xl/worksheets/sheet1.xml': x(sheet.toString()),
  });
}

Uint8List exportXlsx(Store s, {String? dari, String? sampai}) =>
    _xlsxFromRows(exportRows(s, dari: dari, sampai: sampai), 'Laporan');

List<List<String>> posDayRows(Store s, String iso) {
  final list = s.penjualanPada(iso);
  return [
    ['Transaksi POS XeraFarm', '${s.db.farm['nama']}'],
    ['Tanggal', dateLongId(iso)],
    ['Jumlah transaksi', '${list.length}'],
    ['Total penjualan', rp(s.penjualanPadaTotal(iso))],
    [],
    [
      'Produk',
      'Pembeli',
      'Jumlah',
      'Satuan',
      'Harga satuan',
      'Diskon',
      'Total',
      'Uang dibayar',
      'Kembalian',
    ],
    if (list.isEmpty) ['(belum ada transaksi)'],
    for (final e in list)
      [
        '${e['produk']}',
        '${e['pembeli']}',
        '${e['qty']}',
        '${e['satuan']}',
        rp(dv(e['harga'])),
        rp(dv(e['diskon'])),
        rp(totalJual(e)),
        rp(dv(e['bayar'])),
        rp(dv(e['bayar']) - totalJual(e)),
      ],
    [],
    ['TOTAL', '', '', '', '', '', rp(s.penjualanPadaTotal(iso)), '', ''],
  ];
}

List<List<String>> jurnalDayRows(Store s, String iso) {
  final list = s.jurnalPada(iso);
  final masuk = s.jurnalPadaTotal(iso, 'Pemasukan');
  final keluar = s.jurnalPadaTotal(iso, 'Pengeluaran');
  return [
    ['Jurnal Keuangan XeraFarm', '${s.db.farm['nama']}'],
    ['Tanggal', dateLongId(iso)],
    ['Pemasukan', rp(masuk)],
    ['Pengeluaran', rp(keluar)],
    ['Selisih', rp(masuk - keluar)],
    [],
    ['Tipe', 'Kategori', 'Keterangan', 'Metode', 'Jumlah'],
    if (list.isEmpty) ['(belum ada catatan)'],
    for (final e in list)
      [
        '${e['tipe']}',
        '${e['kategori']}',
        '${e['keterangan']}',
        '${e['metode']}',
        '${e['tipe'] == 'Pemasukan' ? '+' : '-'}${rp(dv(e['jumlah']))}',
      ],
    [],
    ['TOTAL PEMASUKAN', '', '', '', rp(masuk)],
    ['TOTAL PENGELUARAN', '', '', '', rp(keluar)],
    ['SELISIH', '', '', '', rp(masuk - keluar)],
  ];
}

Uint8List exportPosDayXlsx(Store s, String iso) =>
    _xlsxFromRows(posDayRows(s, iso), 'POS');
Uint8List exportJurnalDayXlsx(Store s, String iso) =>
    _xlsxFromRows(jurnalDayRows(s, iso), 'Jurnal');

String _pdfText(String v) => v
    .replaceAll('•', '-')
    .replaceAll('—', '-')
    .replaceAll(RegExp(r'[^\x20-\x7E]'), '')
    .replaceAll('\\', r'\\')
    .replaceAll('(', r'\(')
    .replaceAll(')', r'\)');

/// PDF laporan sederhana multi-halaman (teks), tanpa dependensi tambahan.
Uint8List exportPdf(Store s, {String? dari, String? sampai}) {
  final lines = <String>[
    'LAPORAN XERAFARM',
    '${s.db.farm['nama']} - ${s.db.farm['lokasi']}',
    'Tanggal: ${dateId(todayIso())}',
    '',
    'Populasi: ${groupNum(s.populasi)} ekor di ${s.of('kandang').length} kandang',
    'HDP terakhir: ${dec(s.hdpOf(s.produksiTerakhir))}%  FCR: ${dec(s.fcrOf(s.produksiTerakhir), 2)}',
    'Harga telur terbaru: ${s.hargaTelurTerbaru == null ? '-' : '${rp(dv(s.hargaTelurTerbaru!['hargaPerKg']))}/kg'}',
    'Saldo jurnal: ${rp(s.jurnalTotal('Pemasukan') - s.jurnalTotal('Pengeluaran'))}',
    'Piutang belum lunas: ${rp(s.totalBelumLunas('Piutang'))}',
    'Hutang belum lunas: ${rp(s.totalBelumLunas('Hutang'))}',
    'Periode: ${(dari == null && sampai == null) ? 'semua tanggal' : '${dari ?? 'awal'} s.d. ${sampai ?? 'akhir'}'}',
    '',
    'GUDANG: STOK MASUK, KELUAR, SISA, NILAI',
    for (final g in s.ringkasanStok(dari: dari, sampai: sampai))
      '${g['nama']}: masuk ${groupNum(dv(g['masuk']))}, keluar ${groupNum(dv(g['keluar']))}, sisa ${groupNum(dv(g['sisa']))} ${g['satuan']}, nilai sisa ${rp(dv(g['nilaiSisa']))}',
    'Total nilai sisa stok: ${rp(s.ringkasanStok(dari: dari, sampai: sampai).fold(0.0, (a, g) => a + dv(g['nilaiSisa'])))}',
    '',
    'JURNAL: PEMASUKAN, PENGELUARAN, LABA RUGI, ARUS KAS',
    'Pemasukan: ${rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['pemasukan']!)}',
    'Pengeluaran: ${rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['pengeluaran']!)}',
    'Laba rugi: ${rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['labaRugi']!)}',
    'Arus kas neto: ${rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['arusKasNeto']!)} (saldo awal ${rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['saldoAwal']!)}, saldo akhir ${rp(s.ringkasanJurnal(dari: dari, sampai: sampai)['saldoAkhir']!)})',
    '',
    'PERINGATAN',
    if (s.peringatan().isEmpty) 'Tidak ada peringatan.',
    for (final a in s.peringatan()) '- ${a['judul']}: ${a['detail']}',
    '',
  ];
  const datedPdf = {
    'produksi',
    'kesehatan',
    'penjualan',
    'jurnal',
    'jadwal',
    'hargaTelur',
    'hutang',
    'absensi',
    'tugas',
    'afkir',
    'stokMutasi',
  };
  for (final col in Db.keys) {
    final list = datedPdf.contains(col)
        ? s
              .of(col)
              .where((e) => s.dalamRentang('${e['tanggal']}', dari, sampai))
              .toList()
        : s.of(col);
    lines.add(
      '${(_colLabels[col] ?? col).toUpperCase()} (${list.length} catatan)',
    );
    for (final e in list.take(30)) {
      final parts = e.entries
          .where((kv) => kv.key != 'id' && kv.key != 'farmId')
          .map((kv) => '${kv.key}: ${kv.value}')
          .join(' | ');
      lines.add(parts.length > 108 ? '${parts.substring(0, 108)}...' : parts);
    }
    if (list.length > 30)
      lines.add(
        '... dan ${list.length - 30} catatan lain (lihat ekspor Excel)',
      );
    lines.add('');
  }
  return _pdfFromLines(lines);
}

Uint8List _pdfFromLines(List<String> lines) {
  const perPage = 44;
  final pages = <List<String>>[];
  for (var i = 0; i < lines.length; i += perPage) {
    pages.add(lines.sublist(i, math.min(i + perPage, lines.length)));
  }
  if (pages.isEmpty) pages.add([]);
  // objek: 1 katalog, 2 pages, 3 font, lalu pasangan page/content
  final objects = <String>[];
  final kids = [for (var i = 0; i < pages.length; i++) '${4 + i * 2} 0 R']
      .join(' ');
  objects.add('<< /Type /Catalog /Pages 2 0 R >>');
  objects.add('<< /Type /Pages /Kids [$kids] /Count ${pages.length} >>');
  objects.add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>');
  for (var i = 0; i < pages.length; i++) {
    final content = StringBuffer('BT /F1 10 Tf 42 800 Td 14 TL ');
    for (final line in pages[i]) {
      content.write('(${_pdfText(line)}) Tj T* ');
    }
    content.write('ET');
    final stream = content.toString();
    objects.add(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents ${5 + i * 2} 0 R /Resources << /Font << /F1 3 0 R >> >> >>',
    );
    objects.add('<< /Length ${stream.length} >>\nstream\n$stream\nendstream');
  }
  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(out.length);
    out.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
  }
  final xref = out.length;
  out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final o in offsets) {
    out.write('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  out.write(
    'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF',
  );
  return Uint8List.fromList(latin1.encode(out.toString()));
}

Uint8List exportPosDayPdf(Store s, String iso) {
  final list = s.penjualanPada(iso);
  return _pdfFromLines([
    'TRANSAKSI POS XERAFARM',
    '${s.db.farm['nama']} - ${s.db.farm['lokasi']}',
    'Tanggal: ${dateLongId(iso)}',
    'Jumlah transaksi: ${list.length}',
    'Total penjualan: ${rp(s.penjualanPadaTotal(iso))}',
    '',
    if (list.isEmpty) 'Belum ada transaksi pada tanggal ini.',
    for (final e in list)
      '${e['produk']} | ${e['pembeli']} | ${groupNum(dv(e['qty']))} ${e['satuan']} x ${rp(dv(e['harga']))}${dv(e['diskon']) > 0 ? ' - diskon ${rp(dv(e['diskon']))}' : ''} = ${rp(totalJual(e))} (bayar ${rp(dv(e['bayar']))}, kembali ${rp(dv(e['bayar']) - totalJual(e))})',
    '',
    'TOTAL: ${rp(s.penjualanPadaTotal(iso))}',
  ]);
}

Uint8List exportJurnalDayPdf(Store s, String iso) {
  final list = s.jurnalPada(iso);
  final masuk = s.jurnalPadaTotal(iso, 'Pemasukan');
  final keluar = s.jurnalPadaTotal(iso, 'Pengeluaran');
  return _pdfFromLines([
    'JURNAL KEUANGAN XERAFARM',
    '${s.db.farm['nama']} - ${s.db.farm['lokasi']}',
    'Tanggal: ${dateLongId(iso)}',
    'Pemasukan: ${rp(masuk)}',
    'Pengeluaran: ${rp(keluar)}',
    'Selisih: ${rp(masuk - keluar)}',
    '',
    if (list.isEmpty) 'Belum ada catatan pada tanggal ini.',
    for (final e in list)
      '${e['tipe'] == 'Pemasukan' ? '+' : '-'}${rp(dv(e['jumlah']))} | ${e['keterangan']} | ${e['kategori']} | ${e['metode']}',
    '',
    'TOTAL PEMASUKAN: ${rp(masuk)}',
    'TOTAL PENGELUARAN: ${rp(keluar)}',
    'SELISIH: ${rp(masuk - keluar)}',
  ]);
}

Future<void> exportFileAction(
  BuildContext c, {
  required String name,
  required String mime,
  required List<int> bytes,
  String? text,
}) async {
  final act = await showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: XText(name),
      content: const XText(
        'Simpan ke folder Unduhan, atau bagikan ke aplikasi lain (misalnya WhatsApp, Drive, atau email) untuk menyimpannya di awan pilihan Anda.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const XText('Batal'),
        ),
        if (text != null)
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'salin'),
            child: const XText('Salin teks'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'bagikan'),
          child: const XText('Bagikan'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, 'simpan'),
          child: const XText('Simpan'),
        ),
      ],
    ),
  );
  if (act == null || !c.mounted) return;
  if (act == 'salin' && text != null) {
    await Clipboard.setData(ClipboardData(text: text));
    if (c.mounted) snack(c, 'Isi berkas tersalin ke papan klip.');
    return;
  }
  try {
    final res = await _fileChannel.invokeMethod<String>(
      act == 'simpan' ? 'saveToDownloads' : 'shareFile',
      {'name': name, 'mime': mime, 'bytes': Uint8List.fromList(bytes)},
    );
    if (c.mounted) {
      snack(
        c,
        act == 'simpan'
            ? 'Tersimpan: ${res ?? name}'
            : 'Berkas siap dibagikan.',
      );
    }
  } on MissingPluginException {
    if (text != null) {
      await Clipboard.setData(ClipboardData(text: text));
      if (c.mounted) {
        snack(
          c,
          'Simpan berkas tidak tersedia di platform ini; isi tersalin ke papan klip.',
        );
      }
    } else if (c.mounted) {
      snack(c, 'Simpan berkas hanya tersedia di aplikasi Android XeraFarm.');
    }
  } on PlatformException catch (e) {
    if (c.mounted) snack(c, 'Gagal membuat berkas: ${e.message ?? e.code}');
  }
}

// ---------- CRUD generik ----------
class CrudList extends StatelessWidget {
  const CrudList({
    super.key,
    required this.store,
    required this.col,
    required this.fields,
    required this.numKeys,
    required this.icon,
    required this.emptyText,
    required this.titleOf,
    required this.subtitleOf,
    this.chipOf,
    this.defaults = const {},
    this.sortKey,
    this.sortDesc = true,
    this.extraIcon,
    this.extraTooltip,
    this.extraVisible,
    this.extraAction,
    this.header,
    this.addLabel = 'Tambah',
    this.afterSave,
    this.afterDelete,
  });
  final Store store;
  final String col;
  final List<F> fields;
  final List<String> numKeys;
  final IconData icon;
  final String emptyText;
  final String Function(Rec) titleOf;
  final String Function(Rec) subtitleOf;
  final (String, Color)? Function(Rec)? chipOf;
  final Map<String, String> defaults;
  final String? sortKey;
  final bool sortDesc;
  final IconData? extraIcon;
  final String? extraTooltip;
  final bool Function(Rec)? extraVisible;
  final void Function(BuildContext, Rec)? extraAction;
  final Widget? header;
  final String addLabel;
  final void Function(Rec? oldRec, Rec newRec)? afterSave;
  final void Function(Rec rec)? afterDelete;

  Future<void> edit(BuildContext c, [Rec? r]) async {
    final v = await showForm(
      c,
      title: r == null ? 'Tambah $addLabel' : 'Ubah $addLabel',
      fields: fields,
      initial: initFrom(r, fields, defaults),
    );
    if (v == null || !c.mounted) return;
    final rec = recFrom(v, numKeys, id: r?['id'] as String?);
    // hutang: status mengikuti sisa secara otomatis bila sudah lunas penuh
    if (col == 'hutang' &&
        dv(rec['dibayar']) >= dv(rec['jumlah']) &&
        dv(rec['jumlah']) > 0) {
      rec['status'] = 'Lunas';
    }
    store.upsert(col, rec);
    afterSave?.call(r, rec);
    snack(c, 'Data tersimpan.');
  }

  @override
  Widget build(BuildContext context) {
    var list = store.of(col);
    if (sortKey != null) {
      list = [...list]
        ..sort(
          (a, b) => sortDesc
              ? '${b[sortKey]}'.compareTo('${a[sortKey]}')
              : '${a[sortKey]}'.compareTo('${b[sortKey]}'),
        );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        ?header,
        if (list.isEmpty)
          EmptyState(icon: icon, text: emptyText)
        else
          for (final e in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
                  leading: CircleAvatar(
                    backgroundColor: kGreen.withValues(alpha: 0.12),
                    child: Icon(icon, color: kGreen),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: XText(
                          titleOf(e),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (chipOf?.call(e) != null)
                        ChipTag(chipOf!(e)!.$1, color: chipOf!(e)!.$2),
                    ],
                  ),
                  subtitle: XText(subtitleOf(e)),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (extraIcon != null && (extraVisible?.call(e) ?? true))
                        IconButton(
                          tooltip: extraTooltip == null
                              ? null
                              : tx(extraTooltip!),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 38,
                            height: 38,
                          ),
                          icon: Icon(extraIcon, color: kGreen),
                          onPressed: () => extraAction?.call(context, e),
                        ),
                      recordActions(
                        context,
                        onEdit: () => edit(context, e),
                        onDelete: () async {
                          if (await confirmDelete(context, titleOf(e))) {
                            await store.remove(col, '${e['id']}');
                            afterDelete?.call(e);
                            if (context.mounted)
                              snack(context, 'Data terhapus.');
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class CrudPage extends StatelessWidget {
  const CrudPage({
    super.key,
    required this.title,
    required this.list,
    required this.fabLabel,
  });
  final String title;
  final CrudList list;
  final String fabLabel;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: XText(title)),
    floatingActionButton: FloatingActionButton.extended(
      heroTag: null,
      onPressed: () => list.edit(context),
      icon: const Icon(Icons.add),
      label: XText(fabLabel),
    ),
    body: list,
  );
}

List<String> _kandangOptions(Store s) => [
  'Semua kandang',
  ...s.of('kandang').map((e) => '${e['nama']}'),
];
List<String> _karyawanOptions(Store s) {
  final names = s.of('karyawan').map((e) => '${e['nama']}').toList();
  return names.isEmpty ? ['Belum ada karyawan'] : names;
}

CrudList jadwalList(Store s) => CrudList(
  store: s,
  col: 'jadwal',
  addLabel: 'jadwal',
  icon: Icons.event_note_outlined,
  emptyText: 'Belum ada jadwal vaksin atau obat. Tambahkan jadwal pertama.',
  fields: [
    const F('tanggal', 'Tanggal jadwal', type: 'date'),
    const F(
      'jenis',
      'Jenis',
      type: 'select',
      options: ['Vaksin', 'Obat', 'Vitamin', 'Pemeriksaan', 'Sanitasi'],
    ),
    const F('nama', 'Nama vaksin / obat / tindakan'),
    F('kandang', 'Kandang', type: 'select', options: _kandangOptions(s)),
    const F('dosis', 'Dosis / cara pemberian'),
    const F('status', 'Status', type: 'select', options: ['Belum', 'Selesai']),
    const F('catatan', 'Catatan'),
  ],
  numKeys: const [],
  defaults: {'tanggal': daysAgo(-7), 'status': 'Belum'},
  sortKey: 'tanggal',
  sortDesc: false,
  titleOf: (e) => '${e['nama']}',
  subtitleOf: (e) =>
      '${e['jenis']} • ${e['kandang']} • ${dateId('${e['tanggal']}')}\nDosis: ${e['dosis']}${'${e['catatan'] ?? ''}'.isEmpty ? '' : ' • ${e['catatan']}'}',
  chipOf: (e) => '${e['status']}' == 'Selesai'
      ? ('Selesai', kGreen)
      : ('${e['tanggal']}'.compareTo(todayIso()) < 0
            ? ('Lewat jadwal', kRed)
            : ('Belum', kYellow)),
  extraIcon: Icons.check_circle_outline,
  extraTooltip: 'Tandai selesai',
  extraVisible: (e) => '${e['status']}' != 'Selesai',
  extraAction: (c, e) {
    s.upsert('jadwal', {...e, 'status': 'Selesai'});
    snack(c, 'Jadwal ditandai selesai.');
  },
  header: Builder(
    builder: (context) {
      final due = s.jadwalAkanDatang();
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Card(
          color: due.isEmpty ? kGreen : kNavy,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  due.isEmpty
                      ? Icons.check_circle_outline
                      : Icons.notifications_active_outlined,
                  color: kYellow,
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: XText(
                    due.isEmpty
                        ? 'Tidak ada jadwal vaksin/obat dalam 7 hari ke depan.'
                        : '${due.length} pengingat: ${due.first['nama']} pada ${dateId('${due.first['tanggal']}')} dan lainnya dalam 7 hari. Pengingat tampil di Beranda dan menu Peringatan.',
                    style: const TextStyle(
                      color: Colors.white,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  ),
);

class JadwalPage extends StatelessWidget {
  const JadwalPage({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) => CrudPage(
    title: 'Jadwal Vaksin & Obat',
    fabLabel: 'Jadwal',
    list: jadwalList(store),
  );
}

class HargaTelurPage extends StatelessWidget {
  const HargaTelurPage({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) {
    if (!store.can('hargaTelur')) {
      return RestrictedPage(title: 'Harga Telur', role: store.effectiveRole);
    }
    final s = store;
    final urut = s.hargaTelurUrut;
    final last14 = urut.length <= 14 ? urut : urut.sublist(urut.length - 14);
    final terbaru = s.hargaTelurTerbaru;
    final sebelum = urut.length >= 2 ? urut[urut.length - 2] : null;
    final selisih = (terbaru == null || sebelum == null)
        ? 0.0
        : dv(terbaru['hargaPerKg']) - dv(sebelum['hargaPerKg']);
    final list = CrudList(
      store: s,
      col: 'hargaTelur',
      addLabel: 'harga telur',
      icon: Icons.price_change_outlined,
      emptyText: 'Belum ada catatan harga telur harian.',
      fields: const [
        F('tanggal', 'Tanggal', type: 'date'),
        F('hargaPerKg', 'Harga per kg (Rp)', type: 'num'),
        F('hargaPerTray', 'Harga per tray (Rp)', type: 'num'),
        F('sumber', 'Sumber harga'),
        F('catatan', 'Catatan'),
      ],
      numKeys: const ['hargaPerKg', 'hargaPerTray'],
      defaults: {'tanggal': todayIso(), 'sumber': 'Pasar / agen lokal'},
      sortKey: 'tanggal',
      titleOf: (e) => '${rp(dv(e['hargaPerKg']))}/kg',
      subtitleOf: (e) =>
          '${dateId('${e['tanggal']}')} • ${rp(dv(e['hargaPerTray']))}/tray\nSumber: ${e['sumber']}${'${e['catatan'] ?? ''}'.isEmpty ? '' : ' • ${e['catatan']}'}',
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: kGreen,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const XText(
                    'Harga telur terbaru',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  XText(
                    terbaru == null
                        ? '-'
                        : '${rp(dv(terbaru['hargaPerKg']))}/kg',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  XText(
                    terbaru == null
                        ? 'Catat harga hari ini untuk mulai grafik.'
                        : '${dateId('${terbaru['tanggal']}')} • ${rp(dv(terbaru['hargaPerTray']))}/tray${sebelum == null ? '' : ' • ${selisih >= 0 ? 'naik' : 'turun'} ${rp(selisih.abs())} dari catatan sebelumnya'}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SectionTitle('Grafik harga per kg (catatan terakhir)'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: BarRows(
                labels: last14
                    .map(
                      (e) =>
                          '${DateTime.tryParse('${e['tanggal']}')?.day ?? ''}',
                    )
                    .toList(),
                values: last14.map((e) => dv(e['hargaPerKg'])).toList(),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ),
    );
    return CrudPage(title: 'Harga Telur Harian', fabLabel: 'Harga', list: list);
  }
}

class HutangPage extends StatelessWidget {
  const HutangPage({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) {
    if (!store.can('hutang')) {
      return RestrictedPage(title: 'Hutang Piutang', role: store.effectiveRole);
    }
    final s = store;
    final list = CrudList(
      store: s,
      col: 'hutang',
      addLabel: 'hutang/piutang',
      icon: Icons.account_balance_wallet_outlined,
      emptyText: 'Belum ada catatan hutang atau piutang.',
      fields: const [
        F('tanggal', 'Tanggal', type: 'date'),
        F('jenis', 'Jenis', type: 'select', options: ['Piutang', 'Hutang']),
        F('pihak', 'Nama pihak'),
        F('keterangan', 'Keterangan'),
        F('jumlah', 'Jumlah total (Rp)', type: 'num'),
        F('dibayar', 'Sudah dibayar (Rp)', type: 'num'),
        F('jatuhTempo', 'Jatuh tempo', type: 'date'),
        F(
          'status',
          'Status',
          type: 'select',
          options: ['Belum lunas', 'Sebagian', 'Lunas'],
        ),
      ],
      numKeys: const ['jumlah', 'dibayar'],
      defaults: {
        'tanggal': todayIso(),
        'jatuhTempo': daysAgo(-7),
        'dibayar': '0',
      },
      sortKey: 'jatuhTempo',
      sortDesc: false,
      titleOf: (e) => '${e['jenis']} • ${e['pihak']}',
      subtitleOf: (e) =>
          '${e['keterangan']}\nTotal ${rp(dv(e['jumlah']))} • dibayar ${rp(dv(e['dibayar']))} • sisa ${rp(s.sisaHutang(e))}\nJatuh tempo ${dateId('${e['jatuhTempo']}')}',
      chipOf: (e) => (
        '${e['status']}',
        '${e['status']}' == 'Lunas'
            ? kGreen
            : ('${e['status']}' == 'Sebagian' ? kYellow : kRed),
      ),
      extraIcon: Icons.payments_outlined,
      extraTooltip: 'Tandai lunas',
      extraVisible: (e) => '${e['status']}' != 'Lunas',
      extraAction: (c, e) {
        s.upsert('hutang', {
          ...e,
          'dibayar': dv(e['jumlah']),
          'status': 'Lunas',
        });
        snack(c, 'Ditandai lunas.');
      },
      header: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          children: [
            Expanded(
              child: Card(
                color: kGreen,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const XText(
                        'Piutang belum lunas',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      XText(
                        rp(s.totalBelumLunas('Piutang')),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Card(
                color: kNavy,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const XText(
                        'Hutang belum lunas',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      XText(
                        rp(s.totalBelumLunas('Hutang')),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return CrudPage(title: 'Hutang Piutang', fabLabel: 'Catatan', list: list);
  }
}

class KaryawanPage extends StatefulWidget {
  const KaryawanPage({super.key, required this.store});
  final Store store;
  @override
  State<KaryawanPage> createState() => _KaryawanPageState();
}

class _KaryawanPageState extends State<KaryawanPage> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final lists = <CrudList>[
      CrudList(
        store: s,
        col: 'karyawan',
        addLabel: 'karyawan',
        icon: Icons.badge_outlined,
        emptyText: 'Belum ada karyawan. Tambahkan karyawan pertama.',
        fields: const [
          F('nama', 'Nama karyawan'),
          F('jabatan', 'Jabatan'),
          F('telepon', 'Nomor telepon / WhatsApp'),
          F('gaji', 'Gaji per bulan (Rp)', type: 'num'),
          F(
            'status',
            'Status',
            type: 'select',
            options: ['Aktif', 'Cuti', 'Tidak aktif'],
          ),
          F('tanggalMasuk', 'Tanggal masuk', type: 'date'),
        ],
        numKeys: const ['gaji'],
        defaults: {'tanggalMasuk': todayIso()},
        titleOf: (e) => '${e['nama']}',
        subtitleOf: (e) =>
            '${e['jabatan']} • gaji ${rp(dv(e['gaji']))}/bulan\nMasuk ${dateId('${e['tanggalMasuk']}')}${'${e['telepon'] ?? ''}'.isEmpty ? '' : ' • ${e['telepon']}'}',
        chipOf: (e) =>
            ('${e['status']}', '${e['status']}' == 'Aktif' ? kGreen : kYellow),
      ),
      CrudList(
        store: s,
        col: 'absensi',
        addLabel: 'absensi',
        icon: Icons.fact_check_outlined,
        emptyText: 'Belum ada catatan absensi.',
        fields: [
          const F('tanggal', 'Tanggal', type: 'date'),
          F(
            'karyawan',
            'Karyawan',
            type: 'select',
            options: _karyawanOptions(s),
          ),
          const F(
            'status',
            'Status',
            type: 'select',
            options: ['Hadir', 'Izin', 'Sakit', 'Alpa', 'Libur'],
          ),
          const F('jamMasuk', 'Jam masuk (HH:MM)'),
          const F('jamPulang', 'Jam pulang (HH:MM)'),
          const F('catatan', 'Catatan'),
        ],
        numKeys: const [],
        defaults: {'tanggal': todayIso(), 'jamMasuk': '06:00'},
        sortKey: 'tanggal',
        titleOf: (e) => '${e['karyawan']}',
        subtitleOf: (e) =>
            '${dateId('${e['tanggal']}')} • masuk ${e['jamMasuk']}${'${e['jamPulang'] ?? ''}'.isEmpty ? '' : ' • pulang ${e['jamPulang']}'}${'${e['catatan'] ?? ''}'.isEmpty ? '' : '\n${e['catatan']}'}',
        chipOf: (e) => (
          '${e['status']}',
          '${e['status']}' == 'Hadir'
              ? kGreen
              : ('${e['status']}' == 'Alpa' ? kRed : kYellow),
        ),
      ),
      CrudList(
        store: s,
        col: 'tugas',
        addLabel: 'tugas',
        icon: Icons.assignment_outlined,
        emptyText: 'Belum ada tugas karyawan.',
        fields: [
          const F('tanggal', 'Tanggal / tenggat', type: 'date'),
          F(
            'karyawan',
            'Karyawan',
            type: 'select',
            options: _karyawanOptions(s),
          ),
          const F('tugas', 'Tugas'),
          F('kandang', 'Kandang', type: 'select', options: _kandangOptions(s)),
          const F(
            'status',
            'Status',
            type: 'select',
            options: ['Belum', 'Berjalan', 'Selesai'],
          ),
          const F('catatan', 'Catatan'),
        ],
        numKeys: const [],
        defaults: {'tanggal': todayIso()},
        sortKey: 'tanggal',
        sortDesc: false,
        titleOf: (e) => '${e['tugas']}',
        subtitleOf: (e) =>
            '${e['karyawan']} • ${e['kandang']} • ${dateId('${e['tanggal']}')}${'${e['catatan'] ?? ''}'.isEmpty ? '' : '\n${e['catatan']}'}',
        chipOf: (e) => (
          '${e['status']}',
          '${e['status']}' == 'Selesai'
              ? kGreen
              : ('${e['status']}' == 'Berjalan' ? kYellow : kRed),
        ),
        extraIcon: Icons.check_circle_outline,
        extraTooltip: 'Tandai selesai',
        extraVisible: (e) => '${e['status']}' != 'Selesai',
        extraAction: (c, e) {
          s.upsert('tugas', {...e, 'status': 'Selesai'});
          snack(c, 'Tugas ditandai selesai.');
        },
      ),
    ];
    final allLabels = ['Karyawan', 'Absensi', 'Tugas'];
    final visible = s.isOwnerAdmin ? [0, 1, 2] : [1, 2];
    if (tab >= visible.length) tab = visible.length - 1;
    final labels = [for (final i in visible) allLabels[i]];
    return Scaffold(
      appBar: AppBar(
        title: XText(s.isOwnerAdmin ? 'Karyawan' : 'Absensi & Tugas'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => lists[visible[tab]].edit(context),
        icon: const Icon(Icons.add),
        label: XText(labels[tab]),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: SegmentedButton<int>(
              segments: [
                for (var i = 0; i < labels.length; i++)
                  ButtonSegment(value: i, label: XText(labels[i])),
              ],
              selected: {tab},
              onSelectionChanged: (v) => setState(() => tab = v.first),
            ),
          ),
          Expanded(child: lists[visible[tab]]),
        ],
      ),
    );
  }
}

class AfkirPage extends StatelessWidget {
  const AfkirPage({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) {
    final s = store;
    final list = CrudList(
      store: s,
      col: 'afkir',
      addLabel: 'catatan afkir',
      icon: Icons.swap_horiz_outlined,
      emptyText: 'Belum ada catatan afkir ayam.',
      fields: [
        const F('tanggal', 'Tanggal afkir', type: 'date'),
        F('kandang', 'Kandang', type: 'select', options: _kandangOptions(s)),
        const F('jumlah', 'Jumlah ayam (ekor)', type: 'num'),
        const F('hargaPerEkor', 'Harga per ekor (Rp)', type: 'num'),
        const F('pembeli', 'Pembeli'),
        const F('catatan', 'Catatan'),
      ],
      numKeys: const ['jumlah', 'hargaPerEkor'],
      defaults: {'tanggal': todayIso()},
      sortKey: 'tanggal',
      titleOf: (e) => '${groupNum(dv(e['jumlah']))} ekor • ${e['kandang']}',
      subtitleOf: (e) =>
          '${dateId('${e['tanggal']}')} • ${rp(dv(e['hargaPerEkor']))}/ekor • total ${rp(dv(e['jumlah']) * dv(e['hargaPerEkor']))}\nPembeli: ${e['pembeli']}${'${e['catatan'] ?? ''}'.isEmpty ? '' : ' • ${e['catatan']}'}',
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const XText(
            'Umur dan masa produksi per kandang',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: kInk,
            ),
          ),
          const SizedBox(height: 4),
          const XText(
            'Masa produksi dihitung sejak umur 18 minggu. Ayam petelur umumnya diafkir sekitar umur 72-80 minggu.',
            style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 12),
          if (s.of('kandang').isEmpty)
            const EmptyState(
              icon: Icons.home_work_outlined,
              text: 'Belum ada kandang.',
            )
          else
            for (final k in s.of('kandang'))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: kYellow.withValues(alpha: 0.25),
                      child: const Icon(
                        Icons.pets_outlined,
                        color: Color(0xFF9A6700),
                      ),
                    ),
                    title: XText(
                      '${k['nama']}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: XText(
                      'Umur ${groupNum(dv(k['umurMinggu']))} minggu • produksi ${s.umurProduksiMinggu(k)} minggu\n${groupNum(dv(k['populasi']))} ekor • status ${k['status']}',
                    ),
                    isThreeLine: true,
                    trailing: ChipTag(
                      s.statusAfkir(k),
                      color:
                          s.statusAfkir(k).contains('Siap') ||
                              s.statusAfkir(k).contains('Lewat')
                          ? kRed
                          : (s.statusAfkir(k).contains('Persiapan')
                                ? kYellow
                                : kGreen),
                    ),
                  ),
                ),
              ),
          const SectionTitle('Catatan afkir'),
        ],
      ),
    );
    return CrudPage(
      title: 'Afkir & Umur Produksi',
      fabLabel: 'Afkir',
      list: list,
    );
  }
}

class PeringatanPage extends StatelessWidget {
  const PeringatanPage({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) {
    final alerts = store.unreadAlerts;
    final unread = alerts;
    return Scaffold(
      appBar: AppBar(title: const XText('Peringatan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          if (unread.isNotEmpty) ...[
            FilledButton.icon(
              onPressed: () => store.markAlertsRead(alerts),
              icon: const Icon(Icons.done_all),
              label: XText('Tandai semua dibaca (${unread.length})'),
            ),
            const SizedBox(height: 14),
          ],
          if (alerts.isEmpty)
            const EmptyState(
              icon: Icons.check_circle_outline,
              text: 'Semua aman. Tidak ada peringatan saat ini.',
            )
          else
            for (final a in alerts)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          (a['tingkat'] == 'tinggi' ? kRed : kYellow)
                              .withValues(alpha: 0.16),
                      child: Icon(
                        alertIcon('${a['jenis']}'),
                        color: a['tingkat'] == 'tinggi'
                            ? kRed
                            : const Color(0xFF9A6700),
                      ),
                    ),
                    title: XText(
                      '${a['judul']}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: kInk,
                      ),
                    ),
                    subtitle: XText('${a['detail']}'),
                    isThreeLine: true,
                    trailing: TextButton(
                      onPressed: () => store.markAlertRead(a),
                      child: const XText('Tandai dibaca'),
                    ),
                    onTap: () => openAlert(context, store, '${a['jenis']}'),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

IconData alertIcon(String jenis) => switch (jenis) {
  'hdp' => Icons.trending_down,
  'kematian' => Icons.warning_amber_outlined,
  'jadwal' => Icons.event_note_outlined,
  'stok' => Icons.inventory_2_outlined,
  'hutang' => Icons.account_balance_wallet_outlined,
  'afkir' => Icons.swap_horiz_outlined,
  _ => Icons.notifications_outlined,
};

void openAlert(BuildContext c, Store s, String jenis) {
  final page = switch (jenis) {
    'jadwal' => JadwalPage(store: s),
    'stok' => GudangPage(store: s),
    'hutang' => HutangPage(store: s),
    'afkir' => AfkirPage(store: s),
    _ => ProduksiPage(store: s),
  };
  pushPage(c, s, () => page);
}

class KalkulatorPage extends StatefulWidget {
  const KalkulatorPage({super.key, required this.store});
  final Store store;
  @override
  State<KalkulatorPage> createState() => _KalkulatorPageState();
}

class _KalkulatorPageState extends State<KalkulatorPage> {
  final ctrls = <String, TextEditingController>{};
  @override
  void initState() {
    super.initState();
    final s = widget.store;
    final last = s.produksiTerakhir;
    final pakanItem =
        s.of('gudang').where((e) => '${e['kategori']}' == 'Pakan').isEmpty
        ? null
        : s.of('gudang').where((e) => '${e['kategori']}' == 'Pakan').first;
    final pakanGram = (last != null && dv(last['ayamHidup']) > 0)
        ? dv(last['pakanKg']) * 1000 / dv(last['ayamHidup'])
        : 115.0;
    final init = <String, String>{
      'ayam': '${s.populasi > 0 ? s.populasi : 1000}',
      'hdp': dec(s.hdpOf(last) > 0 ? s.hdpOf(last) : 85).replaceAll(',', '.'),
      'berat': '62',
      'hargaTelur':
          '${s.hargaTelurTerbaru == null ? 27000 : iv(s.hargaTelurTerbaru!['hargaPerKg'])}',
      'pakanGram': dec(pakanGram, 0),
      'hargaPakan':
          '${pakanItem == null ? 7200 : iv(pakanItem['hargaSatuan'])}',
      'biayaLain': '0',
    };
    init.forEach((k, v) {
      ctrls[k] = TextEditingController(text: v)
        ..addListener(() => setState(() {}));
    });
  }

  @override
  void dispose() {
    for (final c in ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget field(String key, String label) => Expanded(
    child: TextField(
      controller: ctrls[key],
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: tx(label)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.store.can('kalkulator')) {
      return RestrictedPage(
        title: 'Kalkulator',
        role: widget.store.effectiveRole,
      );
    }
    final r = hitungUntungRugi(
      ayam: dv(ctrls['ayam']!.text),
      hdpPersen: dv(ctrls['hdp']!.text),
      beratTelurGram: dv(ctrls['berat']!.text),
      hargaTelurPerKg: dv(ctrls['hargaTelur']!.text),
      pakanGramPerEkor: dv(ctrls['pakanGram']!.text),
      hargaPakanPerKg: dv(ctrls['hargaPakan']!.text),
      biayaLainHarian: dv(ctrls['biayaLain']!.text),
    );
    final laba = r['labaHarian']!;
    Widget row(String label, String value, {bool bold = false, Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: XText(
                  label,
                  style: TextStyle(
                    color: kMuted,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              XText(
                value,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: color ?? kInk,
                  fontSize: bold ? 17 : 15,
                ),
              ),
            ],
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const XText('Kalkulator Untung Rugi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const XText(
            'Nilai awal diambil dari data peternakan Anda. Ubah angka untuk mencoba skenario harga dan produksi.',
            style: TextStyle(color: kMuted, height: 1.45),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      field('ayam', 'Ayam (ekor)'),
                      const SizedBox(width: 12),
                      field('hdp', 'HDP (%)'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      field('berat', 'Berat telur (gram)'),
                      const SizedBox(width: 12),
                      field('hargaTelur', 'Harga telur/kg (Rp)'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      field('pakanGram', 'Pakan/ekor (gram)'),
                      const SizedBox(width: 12),
                      field('hargaPakan', 'Harga pakan/kg (Rp)'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [field('biayaLain', 'Biaya lain per hari (Rp)')],
                  ),
                ],
              ),
            ),
          ),
          const SectionTitle('Hasil perkiraan'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  row(
                    'Telur dihasilkan',
                    '${groupNum(r['butir']!)} butir • ${dec(r['telurKg']!)} kg',
                  ),
                  row('Pendapatan telur', rp(r['pendapatan']!)),
                  row('Pakan terpakai', '${dec(r['pakanKg']!)} kg'),
                  row('Biaya pakan', rp(r['biayaPakan']!)),
                  row('Total biaya', rp(r['totalBiaya']!)),
                  const Divider(),
                  row(
                    laba >= 0 ? 'Untung per hari' : 'Rugi per hari',
                    rp(laba),
                    bold: true,
                    color: laba >= 0 ? kGreen : kRed,
                  ),
                  row(
                    'Perkiraan per 30 hari',
                    rp(r['labaBulanan']!),
                    color: laba >= 0 ? kGreen : kRed,
                  ),
                  row(
                    'Harga telur impas (BEP)',
                    '${rp(r['bepHargaTelur']!)}/kg',
                  ),
                  row('Margin dari pendapatan', '${dec(r['marginPersen']!)}%'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(
                  text:
                      'Kalkulator XeraFarm: ${ctrls['ayam']!.text} ekor, HDP ${ctrls['hdp']!.text}%, pendapatan ${rp(r['pendapatan']!)}/hari, total biaya ${rp(r['totalBiaya']!)}/hari, ${laba >= 0 ? 'untung' : 'rugi'} ${rp(laba)}/hari (${rp(r['labaBulanan']!)}/30 hari), BEP ${rp(r['bepHargaTelur']!)}/kg.',
                ),
              );
              if (context.mounted)
                snack(context, 'Ringkasan kalkulator tersalin.');
            },
            icon: const Icon(Icons.copy_outlined),
            label: const XText('Salin ringkasan'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
          ),
        ],
      ),
    );
  }
}

class EksporPage extends StatelessWidget {
  const EksporPage({super.key, required this.store});
  final Store store;

  Future<void> restoreFromText(BuildContext c, String text) async {
    final ok = await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: const XText('Pulihkan cadangan?'),
        content: const XText(
          'Seluruh data peternakan saat ini akan diganti isi berkas cadangan. Akun login tetap ada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const XText('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const XText('Pulihkan'),
          ),
        ],
      ),
    );
    if (ok != true || !c.mounted) return;
    final err = store.restoreBackup(text);
    snack(c, err ?? 'Cadangan berhasil dipulihkan.');
  }

  @override
  Widget build(BuildContext context) {
    if (!store.can('ekspor')) {
      return RestrictedPage(
        title: 'Ekspor & cadangan',
        role: store.effectiveRole,
      );
    }
    final s = store;
    final stamp = todayIso();
    Widget tile(IconData icon, String title, String sub, VoidCallback onTap) =>
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: kGreen.withValues(alpha: 0.12),
              child: Icon(icon, color: kGreen),
            ),
            title: XText(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: XText(sub),
            trailing: const Icon(Icons.chevron_right, color: kMuted),
            onTap: onTap,
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const XText('Ekspor & Cadangan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const SectionTitle('Laporan'),
          tile(
            Icons.table_chart_outlined,
            'Ekspor Excel (.xlsx)',
            'Satu lembar laporan semua modul, dibuka Excel dan Google Sheets',
            () {
              exportFileAction(
                context,
                name: 'xerafarm-laporan-$stamp.xlsx',
                mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                bytes: exportXlsx(s),
              );
            },
          ),
          const SizedBox(height: 10),
          tile(
            Icons.description_outlined,
            'Ekspor CSV (.csv)',
            'Teks tabel pemisah titik koma, kompatibel Excel',
            () {
              final csv = exportCsv(s);
              exportFileAction(
                context,
                name: 'xerafarm-laporan-$stamp.csv',
                mime: 'text/csv',
                bytes: utf8.encode(csv),
                text: csv,
              );
            },
          ),
          const SizedBox(height: 10),
          tile(
            Icons.picture_as_pdf_outlined,
            'Laporan PDF (.pdf)',
            'Ringkasan, peringatan, dan data tiap modul',
            () {
              exportFileAction(
                context,
                name: 'xerafarm-laporan-$stamp.pdf',
                mime: 'application/pdf',
                bytes: exportPdf(s),
              );
            },
          ),
          const SectionTitle('Cadangan data (JSON)'),
          tile(
            Icons.backup_outlined,
            'Buat cadangan JSON',
            'Seluruh data peternakan dalam satu berkas',
            () {
              final json = s.exportBackup();
              exportFileAction(
                context,
                name: 'xerafarm-cadangan-$stamp.json',
                mime: 'application/json',
                bytes: utf8.encode(json),
                text: json,
              );
            },
          ),
          const SizedBox(height: 10),
          tile(
            Icons.restore_outlined,
            'Pulihkan dari berkas JSON',
            'Pilih berkas cadangan XeraFarm dari perangkat',
            () async {
              try {
                final text = await _fileChannel.invokeMethod<String>(
                  'pickTextFile',
                );
                if (text != null && context.mounted) {
                  await restoreFromText(context, text);
                }
              } on MissingPluginException {
                if (context.mounted) {
                  snack(
                    context,
                    'Pilih berkas hanya tersedia di aplikasi Android. Gunakan tempel JSON di bawah.',
                  );
                }
              } on PlatformException catch (e) {
                if (context.mounted)
                  snack(
                    context,
                    'Gagal membaca berkas: ${e.message ?? e.code}',
                  );
              }
            },
          ),
          const SizedBox(height: 10),
          tile(
            Icons.content_paste_outlined,
            'Pulihkan dari teks JSON',
            'Tempel isi berkas cadangan secara manual',
            () async {
              final ctrl = TextEditingController();
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const XText('Tempel cadangan JSON'),
                  content: TextField(
                    controller: ctrl,
                    maxLines: 8,
                    decoration: InputDecoration(
                      hintText: tx('{"app":"XeraFarm", ...}'),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const XText('Batal'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const XText('Lanjut'),
                    ),
                  ],
                ),
              );
              if (ok == true && context.mounted) {
                await restoreFromText(context, ctrl.text);
              }
            },
          ),
          const SectionTitle('Isi data saat ini'),
          Card(
            child: Column(
              children: [
                for (final col in Db.keys)
                  ListTile(
                    dense: true,
                    title: XText(_colLabels[col] ?? col),
                    trailing: ChipTag('${s.of(col).length} catatan'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Backend Supabase: perangkat yang masuk ----------
// Mode siap sambung: tanpa project Supabase, aplikasi tetap lokal/offline.
// URL + anon key diisi di aplikasi (atau --dart-define), kata sandi hanya
// diketik pengguna di aplikasi, tidak pernah dikirim ke chat.
const kSupabaseUrlDefine = String.fromEnvironment('SUPABASE_URL');
const kSupabaseAnonDefine = String.fromEnvironment('SUPABASE_ANON_KEY');
const kAppVersion = '1.3.9+23';

String normalizeSupabaseUrl(String v) =>
    v.trim().replaceAll(RegExp(r'/+$'), '');

Map<String, dynamic> devicePayload({
  required String deviceId,
  required String deviceName,
  required String platform,
  String appVersion = kAppVersion,
}) => {
  'p_device_id': deviceId,
  'p_device_name': deviceName.trim().isEmpty ? 'Perangkat' : deviceName.trim(),
  'p_platform': platform,
  'p_app_version': appVersion,
};

class DeviceServer {
  String url = kSupabaseUrlDefine;
  String anonKey = kSupabaseAnonDefine;
  String? accessToken;
  String? refreshToken;
  String? serverEmail;
  String deviceId = '';
  String deviceName = 'HP ini';
  String primaryDeviceId = '';
  bool get isPrimaryDevice =>
      primaryDeviceId.isEmpty || primaryDeviceId == deviceId;
  // Info perangkat saat ini, diambil otomatis dari HP (model, OS, versi).
  String deviceModel = '';
  String deviceManufacturer = '';
  String osName = '';
  String osVersion = '';
  String osDetail = '';
  String appVersion = kAppVersion;

  String get autoDeviceName {
    final m = deviceModel.trim();
    if (m.isEmpty) return deviceName;
    final maker = deviceManufacturer.trim();
    if (maker.isEmpty || m.toLowerCase().startsWith(maker.toLowerCase())) {
      return m;
    }
    return '$maker $m';
  }

  String get osLabel {
    final os = osName.trim().isEmpty ? platformName : osName.trim();
    final v = osVersion.trim();
    final base = v.isEmpty ? os : '$os $v';
    return osDetail.trim().isEmpty ? base : '$base (${osDetail.trim()})';
  }

  Future<void> loadCurrentDeviceInfo() async {
    try {
      final info = await _fileChannel.invokeMapMethod<String, dynamic>(
        'deviceInfo',
      );
      if (info == null) return;
      deviceModel = '${info['model'] ?? ''}'.trim();
      deviceManufacturer = '${info['manufacturer'] ?? ''}'.trim();
      osName = '${info['osName'] ?? ''}'.trim();
      osVersion = '${info['osVersion'] ?? ''}'.trim();
      osDetail = '${info['osDetail'] ?? ''}'.trim();
      final av = '${info['appVersion'] ?? ''}'.trim();
      if (av.isNotEmpty) appVersion = av;
      // Nama bawaan diganti model asli; nama khusus pilihan pengguna tetap.
      if ((deviceName == 'HP ini' || deviceName.trim().isEmpty) &&
          autoDeviceName != deviceName) {
        deviceName = autoDeviceName;
      }
    } catch (_) {
      // Platform tanpa channel native: tampilkan platform Flutter saja.
      osName = platformName;
    }
  }

  bool get configured => url.isNotEmpty && anonKey.isNotEmpty;
  bool get signedIn => configured && (accessToken ?? '').isNotEmpty;
  String get platformName => defaultTargetPlatform.name;

  Map<String, String> get _headers => {
    'apikey': anonKey,
    'Content-Type': 'application/json',
    if (accessToken != null) 'Authorization': 'Bearer $accessToken',
  };

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    url = normalizeSupabaseUrl(p.getString('xf_supa_url') ?? url);
    anonKey = p.getString('xf_supa_anon') ?? anonKey;
    accessToken = p.getString('xf_supa_access');
    refreshToken = p.getString('xf_supa_refresh');
    serverEmail = p.getString('xf_supa_email');
    deviceName = p.getString('xf_device_name') ?? deviceName;
    deviceId = p.getString('xf_device_id') ?? '';
    primaryDeviceId = p.getString('xf_primary_device_id') ?? '';
    if (deviceId.isEmpty) {
      deviceId =
          'xf-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${math.Random().nextInt(1 << 30).toRadixString(36)}';
      await p.setString('xf_device_id', deviceId);
    }
    kIsPrimaryDevice = isPrimaryDevice;
    await loadCurrentDeviceInfo();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('xf_supa_url', url);
    await p.setString('xf_supa_anon', anonKey);
    await p.setString('xf_device_name', deviceName);
    if (accessToken == null) {
      await p.remove('xf_supa_access');
      await p.remove('xf_supa_refresh');
      await p.remove('xf_supa_email');
    } else {
      await p.setString('xf_supa_access', accessToken!);
      await p.setString('xf_supa_refresh', refreshToken ?? '');
      await p.setString('xf_supa_email', serverEmail ?? '');
    }
  }

  Future<void> saveConfig(String newUrl, String newAnon, String name) async {
    url = normalizeSupabaseUrl(newUrl);
    anonKey = newAnon.trim();
    deviceName = name.trim().isEmpty ? 'HP ini' : name.trim();
    await _save();
  }

  String _err(http.Response r) {
    try {
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      return '${j['msg'] ?? j['message'] ?? j['error_description'] ?? j['error'] ?? r.body}';
    } catch (_) {
      return 'Server menjawab ${r.statusCode}.';
    }
  }

  Future<String?> _auth(String path, String email, String password) async {
    if (!configured) return 'Isi Project URL dan anon key dulu.';
    try {
      final r = await http
          .post(
            Uri.parse('$url$path'),
            headers: _headers,
            body: jsonEncode({'email': email.trim(), 'password': password}),
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode >= 400) return _err(r);
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      accessToken = j['access_token'] as String?;
      refreshToken = j['refresh_token'] as String?;
      serverEmail = email.trim().toLowerCase();
      if (accessToken == null) {
        return 'Akun dibuat. Cek email untuk konfirmasi, lalu Masuk server.';
      }
      await _save();
      return await registerDevice();
    } catch (e) {
      return 'Tidak bisa menghubungi server: $e';
    }
  }

  Future<String?> signIn(String email, String password) =>
      _auth('/auth/v1/token?grant_type=password', email, password);
  Future<String?> signUp(String email, String password) =>
      _auth('/auth/v1/signup', email, password);

  Future<String?> registerDevice() async {
    if (!signedIn) return 'Belum masuk server.';
    try {
      final r = await http
          .post(
            Uri.parse('$url/rest/v1/rpc/register_device'),
            headers: _headers,
            body: jsonEncode(
              devicePayload(
                deviceId: deviceId,
                deviceName: deviceName == autoDeviceName
                    ? autoDeviceName
                    : '$deviceName • $autoDeviceName',
                platform: osLabel,
                appVersion: appVersion,
              ),
            ),
          )
          .timeout(const Duration(seconds: 20));
      return r.statusCode >= 400 ? _err(r) : null;
    } catch (e) {
      return 'Gagal mendaftarkan perangkat: $e';
    }
  }

  /// true = perangkat ini masih aktif, false = sudah dicabut.
  Future<bool> heartbeat() async {
    if (!signedIn) return true;
    try {
      final r = await http
          .post(
            Uri.parse('$url/rest/v1/rpc/heartbeat_device'),
            headers: _headers,
            body: jsonEncode({'p_device_id': deviceId}),
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode >= 400) return true; // jangan kunci saat server error
      return jsonDecode(r.body) == true;
    } catch (_) {
      return true; // offline: tetap bisa pakai aplikasi
    }
  }

  Future<(List<Rec>, String?)> listDevices() async {
    if (!signedIn) return (<Rec>[], 'Belum masuk server.');
    try {
      final r = await http
          .post(
            Uri.parse('$url/rest/v1/rpc/list_my_devices'),
            headers: _headers,
            body: '{}',
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode >= 400) return (<Rec>[], _err(r));
      final list = (jsonDecode(r.body) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      return (list, null);
    } catch (e) {
      return (<Rec>[], 'Gagal memuat perangkat: $e');
    }
  }

  /// Cabut satu perangkat: Edge Function dulu (putus sesi seketika),
  /// bila belum dideploy, RPC revoke_device (keluar saat heartbeat).
  Future<String?> revokeDevice(String rowId) async {
    if (!isPrimaryDevice) return kPrimaryOnlyMsg;
    if (!signedIn) return 'Belum masuk server.';
    try {
      final fn = await http
          .post(
            Uri.parse('$url/functions/v1/revoke-device'),
            headers: _headers,
            body: jsonEncode({'device_row_id': rowId}),
          )
          .timeout(const Duration(seconds: 20));
      if (fn.statusCode < 400) return null;
      final r = await http
          .post(
            Uri.parse('$url/rest/v1/rpc/revoke_device'),
            headers: _headers,
            body: jsonEncode({'p_id': rowId}),
          )
          .timeout(const Duration(seconds: 20));
      return r.statusCode >= 400 ? _err(r) : null;
    } catch (e) {
      return 'Gagal mengeluarkan perangkat: $e';
    }
  }

  Future<String?> logoutAllServer() async {
    if (!isPrimaryDevice) return kPrimaryOnlyMsg;
    if (!signedIn) return null;
    try {
      await http
          .post(
            Uri.parse('$url/rest/v1/rpc/revoke_all_devices'),
            headers: _headers,
            body: '{}',
          )
          .timeout(const Duration(seconds: 20));
      await http
          .post(
            Uri.parse('$url/auth/v1/logout?scope=global'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      // Tetap keluar lokal walau server tidak terjangkau.
    }
    accessToken = null;
    refreshToken = null;
    serverEmail = null;
    await _save();
    return null;
  }

  /// Pastikan workspace server ada, simpan id-nya di Store.
  Future<String?> ensureWorkspace(Store s) async {
    if (!signedIn) return 'Belum masuk server. Sambungkan Supabase dulu.';
    if ((s.syncWorkspaceId ?? '').isNotEmpty) return null;
    try {
      final r = await http
          .post(
            Uri.parse('$url/rest/v1/rpc/create_workspace'),
            headers: _headers,
            body: jsonEncode({
              'p_farm_key': '${serverEmail ?? 'owner'}:${s.db.activeFarmId}',
              'p_name': '${s.db.farm['nama']}',
            }),
          )
          .timeout(const Duration(seconds: 25));
      if (r.statusCode >= 400) return _err(r);
      final j = jsonDecode(r.body);
      final id = j is Map ? '${j['id'] ?? ''}' : '$j';
      if (id.isEmpty || id == 'null') {
        return 'Server tidak mengembalikan workspace. Jalankan migration terbaru.';
      }
      s.syncWorkspaceId = id;
      await s._persistSettings();
      return null;
    } catch (e) {
      return 'Tidak bisa menghubungi server: $e';
    }
  }

  Future<String?> pushFarm(Store s) async {
    final err = await ensureWorkspace(s);
    if (err != null) return err;
    final rows = s.syncPayload(s.syncWorkspaceId!);
    try {
      // Kirim per 200 baris agar tidak terlalu besar.
      for (var i = 0; i < rows.length; i += 200) {
        final chunk = rows.sublist(i, math.min(i + 200, rows.length));
        final r = await http
            .post(
              Uri.parse(
                '$url/rest/v1/farm_records?on_conflict=workspace_id,collection,record_id',
              ),
              headers: {
                ..._headers,
                'Prefer': 'resolution=merge-duplicates,return=minimal',
              },
              body: jsonEncode(chunk),
            )
            .timeout(const Duration(seconds: 30));
        if (r.statusCode >= 400) return _err(r);
      }
      s.lastSyncAt = DateTime.now().toIso8601String();
      await s._persistSettings();
      s.touch();
      return null;
    } catch (e) {
      return 'Gagal mengirim data: $e';
    }
  }

  Future<String?> pullFarm(Store s) async {
    final err = await ensureWorkspace(s);
    if (err != null) return err;
    try {
      final r = await http
          .get(
            Uri.parse(
              '$url/rest/v1/farm_records?workspace_id=eq.${s.syncWorkspaceId}'
              '&select=collection,record_id,data,deleted,updated_at'
              '&order=updated_at.asc&limit=5000',
            ),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 30));
      if (r.statusCode >= 400) return _err(r);
      final rows = (jsonDecode(r.body) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      s.applySyncRows(rows);
      s.lastSyncAt = DateTime.now().toIso8601String();
      await s._persistSettings();
      s.touch();
      return null;
    } catch (e) {
      return 'Gagal mengambil data: $e';
    }
  }

  Future<String?> syncNow(Store s) async {
    // Ambil dulu (gabung), lalu kirim hasil gabungan.
    final pullErr = await pullFarm(s);
    if (pullErr != null) return pullErr;
    return pushFarm(s);
  }

  /// Undangan server: kode dibuat server, hanya hash yang disimpan.
  Future<(String?, String?)> createInviteServer(
    Store s,
    String email,
    String role,
  ) async {
    final err = await ensureWorkspace(s);
    if (err != null) return (null, err);
    try {
      final r = await http
          .post(
            Uri.parse('$url/rest/v1/rpc/create_invite'),
            headers: _headers,
            body: jsonEncode({
              'p_workspace_id': s.syncWorkspaceId,
              'p_email': email.trim().toLowerCase(),
              'p_role': role,
            }),
          )
          .timeout(const Duration(seconds: 25));
      if (r.statusCode >= 400) return (null, _err(r));
      final j = jsonDecode(r.body);
      final row = j is List && j.isNotEmpty ? j.first : (j is Map ? j : null);
      return (row is Map ? '${row['code'] ?? ''}' : '$j', null);
    } catch (e) {
      return (null, 'Tidak bisa menghubungi server: $e');
    }
  }

  Future<String?> acceptInviteServer(Store s, String code) async {
    if (!signedIn) return 'Masuk server dulu untuk menerima undangan antar HP.';
    try {
      final r = await http
          .post(
            Uri.parse('$url/rest/v1/rpc/accept_invite'),
            headers: _headers,
            body: jsonEncode({'p_code': code.trim().toUpperCase()}),
          )
          .timeout(const Duration(seconds: 25));
      if (r.statusCode >= 400) return _err(r);
      final decoded = jsonDecode(r.body);
      final j = decoded is List && decoded.isNotEmpty ? decoded.first : decoded;
      if (j is Map) {
        s.syncWorkspaceId = '${j['workspace_id'] ?? s.syncWorkspaceId ?? ''}';
        final role = '${j['role'] ?? ''}';
        if (kRoles.contains(role)) {
          s.user?['role'] = role;
          s._ensureMember('${s.user?['email']}', '${s.user?['name']}', role);
        }
        await s._persistSettings();
        await s._persistAuth();
      }
      return await pullFarm(s);
    } catch (e) {
      return 'Tidak bisa menghubungi server: $e';
    }
  }

  Future<String?> refreshSubscription(Store s) async {
    if (!signedIn) return 'Belum masuk server.';
    try {
      final r = await http
          .get(
            Uri.parse(
              '$url/rest/v1/subscriptions?select=*&order=created_at.desc&limit=1',
            ),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 25));
      if (r.statusCode >= 400) return _err(r);
      final rows = jsonDecode(r.body) as List;
      if (rows.isEmpty) return null;
      final row = Map<String, dynamic>.from(rows.first as Map);
      final active =
          row['status'] == 'active' &&
          (row['current_period_end'] == null ||
              DateTime.tryParse('${row['current_period_end']}')
                      ?.isAfter(DateTime.now()) ==
                  true);
      s.saveAccountField('subscription', {
        ...s.subscription,
        'plan': '${row['plan'] ?? 'Bisnis'}',
        'provider': '${row['provider'] ?? ''}',
        'orderId': '${row['order_id'] ?? ''}',
        'active': active,
        'status': active
            ? 'Bisnis aktif sampai ${row['current_period_end'] ?? '-'}'
            : 'Status server: ${row['status']}',
      });
      return null;
    } catch (e) {
      return 'Gagal cek status: $e';
    }
  }

  /// Tandai perangkat utama. Di server lewat RPC set_primary_device
  /// (migration 20261229000000); tanda lokal selalu disimpan.
  Future<String?> setPrimaryDevice({String? rowId, String? forDeviceId}) async {
    if (!isPrimaryDevice) return kPrimaryOnlyMsg;
    primaryDeviceId = forDeviceId ?? deviceId;
    kIsPrimaryDevice = isPrimaryDevice;
    final p = await SharedPreferences.getInstance();
    await p.setString('xf_primary_device_id', primaryDeviceId);
    if (!signedIn || rowId == null) return null;
    try {
      final r = await http
          .post(
            Uri.parse('$url/rest/v1/rpc/set_primary_device'),
            headers: _headers,
            body: jsonEncode({'p_id': rowId}),
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode >= 400) {
        return 'Tanda utama tersimpan di HP ini. Di server belum: ${_err(r)} Jalankan migration perangkat utama di Supabase.';
      }
      return null;
    } catch (e) {
      return 'Tanda utama tersimpan di HP ini, server belum terjangkau: $e';
    }
  }

  Future<void> signOutLocal() async {
    accessToken = null;
    refreshToken = null;
    serverEmail = null;
    await _save();
  }
}

class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key, required this.store});
  final Store store;
  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  final server = DeviceServer();
  final urlC = TextEditingController();
  final anonC = TextEditingController();
  final nameC = TextEditingController();
  final emailC = TextEditingController();
  final passC = TextEditingController();
  List<Rec> devices = [];
  String? status;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await server.load();
    urlC.text = server.url;
    anonC.text = server.anonKey;
    nameC.text = server.deviceName;
    emailC.text = '${widget.store.user?['email'] ?? ''}';
    if (server.signedIn) {
      if (!await server.heartbeat()) {
        await server.signOutLocal();
        status = 'Perangkat ini sudah dikeluarkan dari akun.';
      } else {
        await _refresh();
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    final (list, err) = await server.listDevices();
    devices = list;
    status = err;
  }

  Future<void> _run(Future<String?> Function() fn, String ok) async {
    setState(() => busy = true);
    final err = await fn();
    if (err == null && server.signedIn) await _refresh();
    if (mounted) {
      setState(() {
        busy = false;
        status = err ?? ok;
      });
    }
  }

  @override
  void dispose() {
    for (final c in [urlC, anonC, nameC, emailC, passC]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(
    TextEditingController c,
    String label, {
    bool obscure = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: c,
      obscureText: obscure,
      decoration: InputDecoration(
        labelText: tx(label),
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const XText('Perangkat yang masuk')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: kGreen.withValues(alpha: 0.12),
                child: Icon(
                  server.isPrimaryDevice
                      ? Icons.star
                      : Icons.smartphone_outlined,
                  color: kGreen,
                ),
              ),
              trailing: server.isPrimaryDevice
                  ? const ChipTag('Utama')
                  : IconButton(
                      tooltip: tx('Jadikan perangkat utama'),
                      icon: const Icon(Icons.star_border, color: kGreen),
                      onPressed: busy
                          ? null
                          : () => _run(
                              () => server.setPrimaryDevice(
                                rowId: devices
                                    .where(
                                      (d) => d['device_id'] == server.deviceId,
                                    )
                                    .map((d) => '${d['id']}')
                                    .firstOrNull,
                              ),
                              'Perangkat ini jadi perangkat utama.',
                            ),
                    ),
              title: XText(
                server.autoDeviceName,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: XText(
                '${server.isPrimaryDevice ? 'Perangkat utama' : 'Perangkat ini'}\nModel: ${server.autoDeviceName}\nOS: ${server.osLabel}\nVersi aplikasi: ${server.appVersion}',
              ),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 14),
          if (status != null) ...[
            Card(
              child: ListTile(
                leading: Icon(
                  server.signedIn
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_outlined,
                  color: kGreen,
                ),
                title: XText(status!),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (server.signedIn) ...[
            const SectionTitle('Sesi perangkat di server'),
            if (devices.isEmpty)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.devices_outlined, color: kMuted),
                  title: XText('Belum ada sesi perangkat lain'),
                  subtitle: XText(
                    'Perangkat lain yang masuk ke akun server yang sama tampil di sini.',
                  ),
                ),
              ),
            for (final d in devices)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: (d['revoked_at'] == null ? kGreen : kRed)
                          .withValues(alpha: 0.12),
                      child: Icon(
                        Icons.smartphone_outlined,
                        color: d['revoked_at'] == null ? kGreen : kRed,
                      ),
                    ),
                    title: XText(
                      '${d['device_name']}${d['device_id'] == server.deviceId ? ' (perangkat ini)' : ''}${d['is_primary'] == true || server.primaryDeviceId == d['device_id'] ? ' • Utama' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: XText(
                      'OS: ${d['platform']}\nVersi aplikasi: ${d['app_version']}\nTerakhir aktif: ${'${d['last_seen_at'] ?? '-'}'.replaceFirst('T', ' ').split('.').first}${d['revoked_at'] != null ? '\nSudah dikeluarkan' : '\nSesi aktif'}',
                    ),
                    isThreeLine: true,
                    trailing: d['revoked_at'] == null
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: tx('Jadikan perangkat utama'),
                                icon: Icon(
                                  d['is_primary'] == true ||
                                          server.primaryDeviceId ==
                                              d['device_id']
                                      ? Icons.star
                                      : Icons.star_border,
                                  color: kGreen,
                                ),
                                onPressed: busy
                                    ? null
                                    : () => _run(
                                        () => server.setPrimaryDevice(
                                          rowId: '${d['id']}',
                                          forDeviceId: '${d['device_id']}',
                                        ),
                                        '${d['device_name']} jadi perangkat utama.',
                                      ),
                              ),
                              IconButton(
                                tooltip: tx('Keluarkan perangkat'),
                                icon: const Icon(Icons.logout, color: kRed),
                                onPressed: busy
                                    ? null
                                    : () async {
                                        final ok = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const XText(
                                              'Keluarkan perangkat?',
                                            ),
                                            content: XText(
                                              '${d['device_name']} akan dikeluarkan dari akun ini.',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, false),
                                                child: const XText('Batal'),
                                              ),
                                              FilledButton(
                                                style: FilledButton.styleFrom(
                                                  backgroundColor: kRed,
                                                ),
                                                onPressed: () =>
                                                    Navigator.pop(ctx, true),
                                                child: const XText('Keluarkan'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (ok == true) {
                                          await _run(
                                            () => server.revokeDevice(
                                              '${d['id']}',
                                            ),
                                            'Perangkat dikeluarkan.',
                                          );
                                          if (d['device_id'] ==
                                              server.deviceId) {
                                            await server.signOutLocal();
                                            if (mounted) setState(() {});
                                          }
                                        }
                                      },
                              ),
                            ],
                          )
                        : null,
                  ),
                ),
              ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: busy
                  ? null
                  : () => _run(() async {
                      await server.registerDevice();
                      return null;
                    }, 'Daftar perangkat diperbarui.'),
              icon: const Icon(Icons.refresh),
              label: const XText('Muat ulang'),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kRed),
              onPressed: busy
                  ? null
                  : () => _run(
                      server.logoutAllServer,
                      'Semua perangkat dikeluarkan.',
                    ),
              icon: const Icon(Icons.devices_other_outlined),
              label: const XText('Keluar semua perangkat'),
            ),
            const SizedBox(height: 18),
          ],
          const SectionTitle('Sambungan server'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _field(urlC, 'Project URL Supabase'),
                  _field(anonC, 'Anon key'),
                  _field(nameC, 'Nama perangkat ini'),
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => _run(() async {
                            await server.saveConfig(
                              urlC.text,
                              anonC.text,
                              nameC.text,
                            );
                            return null;
                          }, 'Sambungan tersimpan.'),
                    child: const XText('Simpan sambungan'),
                  ),
                  const SizedBox(height: 16),
                  _field(emailC, 'Email akun server'),
                  _field(passC, 'Kata sandi akun server', obscure: true),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  await server.saveConfig(
                                    urlC.text,
                                    anonC.text,
                                    nameC.text,
                                  );
                                  await _run(
                                    () =>
                                        server.signIn(emailC.text, passC.text),
                                    'Masuk server sebagai ${server.serverEmail}.',
                                  );
                                },
                          child: const XText('Masuk server'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  await server.saveConfig(
                                    urlC.text,
                                    anonC.text,
                                    nameC.text,
                                  );
                                  await _run(
                                    () =>
                                        server.signUp(emailC.text, passC.text),
                                    'Akun server dibuat dan perangkat terdaftar.',
                                  );
                                },
                          child: const XText('Daftar server'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/logo-full-small.png',
                  width: w * 0.62 > 280 ? 280 : w * 0.62,
                  fit: BoxFit.contain,
                  errorBuilder: (c, e, s) => const XText(
                    'XeraFarm',
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      color: kNavy,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const XText(
                  'Sistem Informasi Pencatatan Peternakan',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kMuted, fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 28),
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    color: kLogoGreen,
                    strokeWidth: 3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------- Foto profil ----------
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.store, this.radius = 24});
  final Store store;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final b64 = '${store.user?['photoBase64'] ?? ''}';
    final name = '${store.user?['name'] ?? 'X'}';
    ImageProvider? image;
    if (b64.isNotEmpty) {
      try {
        image = MemoryImage(base64Decode(b64));
      } catch (_) {
        image = null;
      }
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: kYellow,
      backgroundImage: image,
      child: image == null
          ? XText(
              (name.isEmpty ? 'X' : name[0]).toUpperCase(),
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: kInk,
                fontSize: radius * 0.8,
              ),
            )
          : null,
    );
  }
}

Future<void> gantiFotoProfil(BuildContext c, Store s) async {
  final hasPhoto = '${s.user?['photoBase64'] ?? ''}'.isNotEmpty;
  final act = await showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: const XText('Foto profil'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ProfileAvatar(store: s, radius: 42),
          const SizedBox(height: 12),
          const XText(
            'Pilih foto dari galeri atau ambil dengan kamera. Foto diperkecil dan tersimpan lokal di perangkat ini.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const XText('Batal'),
        ),
        if (hasPhoto)
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'hapus'),
            child: const XText('Hapus foto', style: TextStyle(color: kRed)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'kamera'),
          child: const XText('Kamera'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, 'galeri'),
          child: const XText('Galeri'),
        ),
      ],
    ),
  );
  if (act == null || !c.mounted) return;
  if (act == 'hapus') {
    s.saveAccountField('photoBase64', null);
    snack(c, 'Foto profil dihapus.');
    return;
  }
  try {
    final b64 = await _fileChannel.invokeMethod<String>('pickImage', {
      'source': act,
    });
    if (b64 == null || b64.isEmpty) return;
    s.saveAccountField('photoBase64', b64);
    if (c.mounted) snack(c, 'Foto profil tersimpan di perangkat ini.');
  } on MissingPluginException {
    if (c.mounted)
      snack(
        c,
        'Galeri/kamera hanya tersedia di aplikasi Android/iOS XeraFarm.',
      );
  } on PlatformException catch (e) {
    if (c.mounted) snack(c, 'Gagal mengambil foto: ${e.message ?? e.code}');
  }
}

// ---------- v1.3.0: halaman tim, denah, QRIS, notifikasi, sinkron, langganan ----------
const _notifChannel = MethodChannel('id.irfan.xerafarm/notifications');

class NotifService {
  static Future<bool> requestPermission() async {
    try {
      return await _notifChannel.invokeMethod<bool>('requestPermission') ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<int> scheduleAll(Store s) async {
    final list = s.notificationSchedule();
    try {
      await _notifChannel.invokeMethod('scheduleAll', {'items': list});
    } catch (_) {
      // Bukan Android / izin belum ada: jadwal tetap tampil di aplikasi.
    }
    return list.length;
  }

  static Future<bool> showNow(String title, String body) async {
    try {
      return await _notifChannel.invokeMethod<bool>('showNow', {
            'title': title,
            'body': body,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }
}

class MembersPage extends StatefulWidget {
  const MembersPage({super.key, required this.store});
  final Store store;
  @override
  State<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends State<MembersPage> {
  Future<void> inviteDialog() async {
    final emailC = TextEditingController();
    final phoneC = TextEditingController();
    var role = 'kasir';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const XText('Undang karyawan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: emailC,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: tx('Email karyawan'),
                  hintText: tx('nama@email.com'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneC,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: tx('WhatsApp karyawan (opsional)'),
                  hintText: tx('08xxxxxxxxxx'),
                ),
              ),
              const SizedBox(height: 14),
              const XText(
                'Peran',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final r in const ['admin', 'kasir', 'kandang'])
                    ChoiceChip(
                      label: XText(roleLabel(r)),
                      selected: role == r,
                      onSelected: (_) => setLocal(() => role = r),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              XText(
                role == 'admin'
                    ? 'Admin: semua menu operasional, jurnal, laporan, dan undangan. Tidak bisa menghapus akun atau mengubah Pemilik.'
                    : role == 'kasir'
                    ? 'Kasir: Beranda terbatas, POS, Gudang lihat saja, QRIS, printer.'
                    : 'Karyawan Kandang: kandang, produksi, kesehatan, tugas, Gudang lihat saja. Tanpa POS, jurnal, laporan.',
                style: const TextStyle(color: kMuted, fontSize: 12.5),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const XText('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const XText('Buat kode undangan'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final (inv, err) = widget.store.createInvite(emailC.text, role);
    if (err != null) {
      snack(context, err);
      return;
    }
    await shareInvite(inv!, phone: phoneC.text);
  }

  Future<void> shareInvite(Rec inv, {String phone = ''}) async {
    final text = widget.store.inviteShareText(inv);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const XText('Kode undangan siap'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: XText(
                  '${inv['code']}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: kGreenDark,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              XText(text, style: const TextStyle(height: 1.45)),
              const SizedBox(height: 10),
              const XText(
                'Mode lokal: kode ini berlaku di perangkat ini. '
                'Untuk HP karyawan yang berbeda, sambungkan Supabase '
                'di menu Sinkron agar undangan berlaku antar HP.',
                style: TextStyle(color: kMuted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const XText('Tutup'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (ctx.mounted) snack(ctx, 'Teks undangan tersalin.');
            },
            icon: const Icon(Icons.copy_outlined, size: 18),
            label: const XText('Salin teks'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final subject = Uri.encodeComponent(
                'Undangan bergabung ke ${widget.store.db.farm['nama']} di XeraFarm',
              );
              final url =
                  'mailto:${inv['email']}?subject=$subject&body=${Uri.encodeComponent(text)}';
              try {
                await _fileChannel.invokeMethod<bool>('openUrl', {'url': url});
              } on MissingPluginException {
                await Clipboard.setData(ClipboardData(text: text));
                if (ctx.mounted) {
                  snack(ctx, 'Aplikasi email tidak tersedia, teks tersalin.');
                }
              } on PlatformException {
                await Clipboard.setData(ClipboardData(text: text));
                if (ctx.mounted) {
                  snack(ctx, 'Email tidak bisa dibuka, teks tersalin.');
                }
              }
            },
            icon: const Icon(Icons.mail_outline, size: 18),
            label: const XText('Kirim Email'),
          ),
          FilledButton.icon(
            onPressed: () async {
              var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
              if (digits.startsWith('0')) digits = '62${digits.substring(1)}';
              final url =
                  'https://wa.me/$digits?text=${Uri.encodeComponent(text)}';
              try {
                await _fileChannel.invokeMethod<bool>('openUrl', {'url': url});
              } on MissingPluginException {
                await Clipboard.setData(ClipboardData(text: text));
                if (ctx.mounted) {
                  snack(ctx, 'WhatsApp tidak tersedia, teks tersalin.');
                }
              } on PlatformException {
                await Clipboard.setData(ClipboardData(text: text));
                if (ctx.mounted) {
                  snack(ctx, 'WhatsApp tidak bisa dibuka, teks tersalin.');
                }
              }
            },
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: const XText('Kirim WhatsApp'),
          ),
        ],
      ),
    );
  }

  Future<void> changeRole(Rec m) async {
    var role = '${m['role']}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: XText('Peran ${m['name']}'),
          content: Wrap(
            spacing: 8,
            children: [
              for (final r in const ['admin', 'kasir', 'kandang'])
                ChoiceChip(
                  label: XText(roleLabel(r)),
                  selected: role == r,
                  onSelected: (_) => setLocal(() => role = r),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const XText('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const XText('Simpan peran'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final err = widget.store.changeMemberRole('${m['id']}', role);
    snack(context, err ?? 'Peran diubah menjadi ${roleLabel(role)}.');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    if (!s.can('invite')) {
      return RestrictedPage(title: 'Anggota & undangan', role: s.effectiveRole);
    }
    final members = s.farmMembers;
    final invites = s.farmInvites;
    return Scaffold(
      appBar: AppBar(title: const XText('Anggota & undangan')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: inviteDialog,
        icon: const Icon(Icons.group_add_outlined),
        label: const XText('Undang karyawan'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          Card(
            color: kGreen,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.groups_outlined, color: kYellow, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        XText(
                          '${s.db.farm['nama']}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        const XText(
                          'Satu tampilan aplikasi, menu dibatasi peran masing-masing.',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  RoleBadge(s.effectiveRole, onDark: true),
                ],
              ),
            ),
          ),
          const SectionTitle('Anggota'),
          if (members.isEmpty)
            const EmptyState(
              icon: Icons.group_outlined,
              text: 'Belum ada anggota.',
            )
          else
            Card(
              child: Column(
                children: [
                  for (final m in members) ...[
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: kGreen.withValues(alpha: 0.12),
                        child: XText(
                          ('${m['name']}'.isEmpty ? '?' : '${m['name']}'[0])
                              .toUpperCase(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            color: kGreenDark,
                          ),
                        ),
                      ),
                      title: XText(
                        '${m['name']}${'${m['email']}' == s.sessionEmail ? ' (Anda)' : ''}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: XText(
                        '${m['email']}${'${m['status']}' == 'removed' ? '\nSudah dikeluarkan' : ''}',
                      ),
                      isThreeLine: '${m['status']}' == 'removed',
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RoleBadge('${m['role']}'),
                          if ('${m['role']}' != 'pemilik' &&
                              '${m['status']}' == 'active')
                            PopupMenuButton<String>(
                              tooltip: tx('Kelola anggota'),
                              onSelected: (v) async {
                                if (v == 'role') await changeRole(m);
                                if (v == 'remove' &&
                                    await confirmDelete(
                                      context,
                                      'Akses ${m['name']}',
                                    )) {
                                  final err = s.removeMember('${m['id']}');
                                  if (context.mounted) {
                                    snack(
                                      context,
                                      err ?? 'Anggota dikeluarkan.',
                                    );
                                  }
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'role',
                                  child: XText('Ubah peran'),
                                ),
                                PopupMenuItem(
                                  value: 'remove',
                                  child: XText(
                                    'Keluarkan anggota',
                                    style: TextStyle(color: kRed),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    if (m != members.last) const Divider(height: 1),
                  ],
                ],
              ),
            ),
          const SectionTitle('Undangan'),
          if (invites.isEmpty)
            const EmptyState(
              icon: Icons.mail_outline,
              text: 'Belum ada undangan. Ketuk Undang karyawan untuk membuat kode.',
            )
          else
            for (final inv in invites)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: kYellow.withValues(alpha: 0.25),
                      child: const Icon(
                        Icons.mark_email_unread_outlined,
                        color: kInk,
                      ),
                    ),
                    title: XText(
                      '${inv['email']}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: XText(
                      '${roleLabel('${inv['role']}')} - ${switch (s.inviteStatus(inv)) {
                        'pending' => 'menunggu diterima, kode ${inv['code']}',
                        'accepted' => 'sudah diterima',
                        'revoked' => 'dicabut',
                        _ => 'kedaluwarsa',
                      }}',
                    ),
                    trailing: s.inviteStatus(inv) == 'pending'
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: tx('Bagikan lagi'),
                                icon: const Icon(
                                  Icons.share_outlined,
                                  color: kGreen,
                                ),
                                onPressed: () => shareInvite(inv),
                              ),
                              IconButton(
                                tooltip: tx('Cabut undangan'),
                                icon: const Icon(
                                  Icons.block_outlined,
                                  color: kRed,
                                ),
                                onPressed: () async {
                                  if (await confirmDelete(
                                    context,
                                    'Undangan ${inv['email']}',
                                  )) {
                                    final err = s.revokeInvite('${inv['id']}');
                                    if (context.mounted) {
                                      snack(
                                        context,
                                        err ?? 'Undangan dicabut.',
                                      );
                                    }
                                  }
                                },
                              ),
                            ],
                          )
                        : null,
                  ),
                ),
              ),
          const SizedBox(height: 8),
          const XText(
            'Catatan: undangan lokal berlaku di perangkat ini (cocok untuk '
            'HP kasir/kandang bersama atau mencoba peran). Undangan antar '
            'HP memakai Supabase setelah server disambungkan.',
            style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.45),
          ),
        ],
      ),
    );
  }
}

// ---------- Denah kandang (peta OpenStreetMap) ----------
// v1.3.1: penanda kandang di peta nyata. Koordinat disimpan sebagai
// field `lat`/`lng` pada record kandang, jadi ikut tersimpan lokal,
// cadangan, dan sinkron seperti field lain.
const kBatamCenter = LatLng(1.13, 104.05);

LatLng? kandangLatLng(Rec e) {
  final lat = e['lat'], lng = e['lng'];
  if (lat is num && lng is num) {
    final la = lat.toDouble(), lo = lng.toDouble();
    if (la >= -90 && la <= 90 && lo >= -180 && lo <= 180) {
      return LatLng(la, lo);
    }
  }
  return null;
}

bool kandangLocked(Rec e) => e['lokasiTerkunci'] != false;

LatLng? parseLatLngInput(String latText, String lngText) {
  var a = latText.trim(), b = lngText.trim();
  // Tempel satu baris "lat, lng" di kolom pertama juga diterima.
  if (b.isEmpty && a.contains(',')) {
    final parts = a.split(',');
    if (parts.length == 2) {
      a = parts[0].trim();
      b = parts[1].trim();
    }
  }
  final la = double.tryParse(a.replaceAll(',', '.'));
  final lo = double.tryParse(b.replaceAll(',', '.'));
  if (la == null || lo == null) return null;
  if (la < -90 || la > 90 || lo < -180 || lo > 180) return null;
  return LatLng(la, lo);
}

String coordText(LatLng p) =>
    '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}';

class DenahPage extends StatefulWidget {
  const DenahPage({super.key, required this.store});
  final Store store;
  @override
  State<DenahPage> createState() => _DenahPageState();
}

class _DenahPageState extends State<DenahPage> {
  final _map = MapController();
  String? _selectedId;
  bool _satellite = false;
  bool _locating = false;
  bool _dragging = false;
  LatLng? _myLocation;
  final Map<String, LatLng> _dragPoints = {};
  String? _dragId;
  Offset? _dragStartPos;
  LatLng? _dragStartPoint;

  Store get s => widget.store;

  @override
  void initState() {
    super.initState();
    final list = s.of('kandang');
    final marked = list.where((e) => kandangLatLng(e) != null).toList();
    _selectedId =
        (marked.isNotEmpty
                ? marked.first
                : (list.isNotEmpty ? list.first : null))?['id']
            as String?;
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  LatLng? pointOf(Rec e) => _dragPoints['${e['id']}'] ?? kandangLatLng(e);

  Rec? selectedOf(List<Rec> list) {
    for (final e in list) {
      if ('${e['id']}' == _selectedId) return e;
    }
    return list.isEmpty ? null : list.first;
  }

  void _savePoint(Rec e, LatLng p) {
    if (kandangLocked(e)) {
      snack(
        context,
        'Lokasi ${e['nama']} terkunci. Buka kunci dulu untuk mengubahnya.',
      );
      return;
    }
    final copy = Map<String, dynamic>.from(e)
      ..['lat'] = double.parse(p.latitude.toStringAsFixed(7))
      ..['lng'] = double.parse(p.longitude.toStringAsFixed(7));
    s.upsert('kandang', copy);
  }

  void _setLocked(Rec e, bool locked) {
    final copy = Map<String, dynamic>.from(e)..['lokasiTerkunci'] = locked;
    s.upsert('kandang', copy);
    snack(
      context,
      locked
          ? 'Lokasi ${e['nama']} dikunci. Penanda tidak bisa digeser.'
          : 'Kunci lokasi ${e['nama']} dibuka. Penanda bisa digeser.',
    );
  }

  Future<void> _inputKoordinat(Rec e) async {
    if (kandangLocked(e)) {
      snack(context, 'Lokasi ${e['nama']} terkunci. Buka kunci dulu.');
      return;
    }
    final cur = pointOf(e);
    final latCtrl = TextEditingController(
      text: cur == null ? '' : cur.latitude.toStringAsFixed(7),
    );
    final lngCtrl = TextEditingController(
      text: cur == null ? '' : cur.longitude.toStringAsFixed(7),
    );
    String? error;
    final point = await showDialog<LatLng>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: XText('Input koordinat ${e['nama']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: latCtrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: InputDecoration(
                  labelText: tx('Latitude (lat)'),
                  hintText: tx('Contoh: 1.1305000 atau tempel lat, lng'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: lngCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: InputDecoration(
                  labelText: tx('Longitude (lng)'),
                  hintText: tx('Contoh: 104.0495000'),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                XText(
                  error!,
                  style: const TextStyle(color: kRed, fontSize: 12.5),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const XText('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final parsed = parseLatLngInput(latCtrl.text, lngCtrl.text);
                if (parsed == null) {
                  setLocal(
                    () => error = 'Koordinat tidak valid. Lat -90 sampai 90, lng -180 sampai 180.',
                  );
                  return;
                }
                Navigator.pop(ctx, parsed);
              },
              child: const XText('Simpan koordinat'),
            ),
          ],
        ),
      ),
    );
    if (point == null || !mounted) return;
    _savePoint(e, point);
    _map.move(point, _map.camera.zoom < 16 ? 16.0 : _map.camera.zoom);
    snack(context, 'Koordinat ${e['nama']} disimpan di ${coordText(point)}.');
  }

  void _focus(Rec e) {
    setState(() => _selectedId = '${e['id']}');
    final p = pointOf(e);
    if (p != null) {
      final z = _map.camera.zoom < 16 ? 16.0 : _map.camera.zoom;
      _map.move(p, z);
    }
  }

  Future<LatLng?> _locate({required bool moveCamera}) async {
    if (_locating) return _myLocation;
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) {
          snack(context, 'GPS perangkat mati. Nyalakan lokasi lalu coba lagi.');
        }
        return null;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) {
          snack(
            context,
            perm == LocationPermission.deniedForever
                ? 'Izin lokasi ditolak permanen. Buka Pengaturan aplikasi untuk mengizinkan lokasi.'
                : 'Izin lokasi tidak diberikan.',
          );
        }
        return null;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      final p = LatLng(pos.latitude, pos.longitude);
      if (!mounted) return p;
      setState(() => _myLocation = p);
      if (moveCamera) {
        final z = _map.camera.zoom < 16 ? 16.0 : _map.camera.zoom;
        _map.move(p, z);
      }
      return p;
    } catch (_) {
      if (mounted) {
        snack(context, 'Lokasi tidak bisa diambil. Coba lagi di area terbuka.');
      }
      return null;
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Widget _markerChild(Rec e, bool selected, bool canEdit) {
    // Listener (bukan GestureDetector pan) supaya seretan penanda tidak
    // kalah arena gestur dari peta; peta dikunci selama menyeret.
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: canEdit
          ? (ev) => setState(() {
              _selectedId = '${e['id']}';
              _dragging = true;
              _dragId = '${e['id']}';
              _dragStartPos = ev.position;
              _dragStartPoint = pointOf(e);
            })
          : null,
      onPointerMove: canEdit
          ? (ev) {
              if (_dragId != '${e['id']}' ||
                  _dragStartPos == null ||
                  _dragStartPoint == null) {
                return;
              }
              final delta = ev.position - _dragStartPos!;
              if (delta.distance < 4) return;
              final cam = _map.camera;
              final next = cam.screenOffsetToLatLng(
                cam.latLngToScreenOffset(_dragStartPoint!) + delta,
              );
              setState(() => _dragPoints['${e['id']}'] = next);
            }
          : null,
      onPointerUp: canEdit
          ? (_) {
              final p = _dragPoints.remove('${e['id']}');
              setState(() {
                _dragging = false;
                _dragId = null;
                _dragStartPos = null;
                _dragStartPoint = null;
              });
              if (p != null) {
                _savePoint(e, p);
                snack(
                  context,
                  'Penanda ${e['nama']} disimpan di ${coordText(p)}.',
                );
              } else {
                _focus(e);
              }
            }
          : null,
      onPointerCancel: canEdit
          ? (_) => setState(() {
              _dragPoints.remove('${e['id']}');
              _dragging = false;
              _dragId = null;
              _dragStartPos = null;
              _dragStartPoint = null;
            })
          : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: canEdit ? null : () => _focus(e),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 104),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: selected ? kGreen : Colors.white,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: kGreen, width: selected ? 1.6 : 1),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 4),
                ],
              ),
              child: XText(
                '${e['nama']}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: selected ? Colors.white : kGreenDark,
                ),
              ),
            ),
            Icon(
              Icons.location_on,
              size: selected ? 40 : 34,
              color: selected ? kYellow : kGreen,
              shadows: const [Shadow(color: Colors.black45, blurRadius: 3)],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!s.can('denah')) {
      return RestrictedPage(title: 'Denah kandang', role: s.effectiveRole);
    }
    final list = s.of('kandang');
    final canEdit = s.canEdit('denah');
    final selected = selectedOf(list);
    final marked = list.where((e) => pointOf(e) != null).toList();
    final points = [for (final e in marked) pointOf(e)!];
    final center = points.isEmpty
        ? kBatamCenter
        : LatLng(
            points.fold(0.0, (a, p) => a + p.latitude) / points.length,
            points.fold(0.0, (a, p) => a + p.longitude) / points.length,
          );
    final selPoint = selected == null ? null : pointOf(selected);

    return Scaffold(
      appBar: AppBar(title: const XText('Denah kandang')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: false,
                        icon: Icon(Icons.map_outlined, size: 18),
                        label: XText('Peta'),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: Icon(Icons.satellite_alt_outlined, size: 18),
                        label: XText('Satelit'),
                      ),
                    ],
                    selected: {_satellite},
                    onSelectionChanged: (v) =>
                        setState(() => _satellite = v.first),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: _locating ? null : () => _locate(moveCamera: true),
                  icon: _locating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.my_location, size: 18),
                  label: const XText('Lokasi saya'),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _map,
                      options: MapOptions(
                        initialCenter: center,
                        initialZoom: points.isEmpty ? 12 : 16,
                        initialCameraFit: points.length > 1
                            ? CameraFit.bounds(
                                bounds: LatLngBounds.fromPoints(points),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 64,
                                  vertical: 76,
                                ),
                                maxZoom: 17,
                              )
                            : null,
                        minZoom: 3,
                        maxZoom: 19,
                        interactionOptions: InteractionOptions(
                          flags: _dragging
                              ? InteractiveFlag.none
                              : InteractiveFlag.all & ~InteractiveFlag.rotate,
                        ),
                        onTap: (_, p) {
                          if (selected == null) return;
                          if (!canEdit) {
                            snack(
                              context,
                              'Peran ${roleLabel(s.effectiveRole)} hanya bisa melihat denah.',
                            );
                            return;
                          }
                          if (kandangLocked(selected)) {
                            snack(
                              context,
                              'Lokasi ${selected['nama']} terkunci. Buka kunci dulu untuk menggeser penanda.',
                            );
                            return;
                          }
                          _savePoint(selected, p);
                          snack(
                            context,
                            'Penanda ${selected['nama']} disimpan di ${coordText(p)}.',
                          );
                        },
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: _satellite
                              ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
                              : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'id.irfan.xerafarm',
                          maxNativeZoom: _satellite ? 18 : 19,
                          maxZoom: 19,
                        ),
                        MarkerLayer(
                          markers: [
                            for (final e in marked)
                              Marker(
                                point: pointOf(e)!,
                                width: 110,
                                height: 72,
                                alignment: Alignment.bottomCenter,
                                child: _markerChild(
                                  e,
                                  '${e['id']}' == '${selected?['id']}',
                                  canEdit && !kandangLocked(e),
                                ),
                              ),
                            if (_myLocation != null)
                              Marker(
                                point: _myLocation!,
                                width: 44,
                                height: 44,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1A73E8),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black38,
                                        blurRadius: 5,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.person,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        SimpleAttributionLayer.singleLink(
                          text: _satellite
                              ? '© Esri, Maxar, Earthstar Geographics'
                              : '© OpenStreetMap contributors',
                          backgroundColor: Colors.white.withValues(alpha: 0.88),
                          foregroundColor: kInk,
                          textStyle: const TextStyle(fontSize: 10.5),
                        ),
                      ],
                    ),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Column(
                        children: [
                          for (final (icon, delta, tip) in [
                            (Icons.add, 1.0, 'Perbesar peta'),
                            (Icons.remove, -1.0, 'Perkecil peta'),
                          ]) ...[
                            Material(
                              color: Colors.white,
                              shape: const CircleBorder(),
                              elevation: 2,
                              child: IconButton(
                                tooltip: tx(tip),
                                style: IconButton.styleFrom(
                                  minimumSize: const Size(44, 44),
                                  padding: EdgeInsets.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon: Icon(icon, color: kGreenDark),
                                onPressed: () => _map.move(
                                  _map.camera.center,
                                  (_map.camera.zoom + delta).clamp(3, 19),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (selected != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.home_work_outlined,
                                color: kGreen,
                                size: 20,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: XText(
                                  '${selected['nama']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              ChipTag('${selected['status']}'),
                            ],
                          ),
                          const SizedBox(height: 3),
                          XText(
                            '${selected['tipe']} - ${groupNum(dv(selected['populasi']))}/${groupNum(dv(selected['kapasitas']))} ekor - umur ${groupNum(dv(selected['umurMinggu']))} minggu',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: kMuted,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Icon(
                                selPoint == null
                                    ? Icons.location_off_outlined
                                    : Icons.place,
                                size: 16,
                                color: selPoint == null ? kRed : kGreen,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: XText(
                                  selPoint == null
                                      ? 'Belum ditandai di peta'
                                      : '${coordText(selPoint)}${kandangLocked(selected) ? ' - terkunci' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: selPoint == null ? kRed : kGreenDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (canEdit) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.tonalIcon(
                                    onPressed: () => _setLocked(
                                      selected,
                                      !kandangLocked(selected),
                                    ),
                                    icon: Icon(
                                      kandangLocked(selected)
                                          ? Icons.lock_open_outlined
                                          : Icons.lock_outlined,
                                      size: 17,
                                    ),
                                    label: XText(
                                      kandangLocked(selected)
                                          ? 'Buka kunci lokasi'
                                          : 'Kunci lokasi',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: kandangLocked(selected)
                                        ? null
                                        : () => _inputKoordinat(selected),
                                    icon: const Icon(
                                      Icons.pin_drop_outlined,
                                      size: 17,
                                    ),
                                    label: const XText(
                                      'Input koordinat',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.tonalIcon(
                                    onPressed:
                                        kandangLocked(selected) || _locating
                                        ? null
                                        : () async {
                                            final p = await _locate(
                                              moveCamera: true,
                                            );
                                            if (p == null || !context.mounted) {
                                              return;
                                            }
                                            _savePoint(selected, p);
                                            snack(
                                              context,
                                              'Penanda ${selected['nama']} ditandai di lokasi Anda (${coordText(p)}).',
                                            );
                                          },
                                    icon: const Icon(Icons.gps_fixed, size: 17),
                                    label: const XText(
                                      'Tandai di sini',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed:
                                        selPoint == null ||
                                            kandangLocked(selected)
                                        ? null
                                        : () {
                                            final copy =
                                                Map<String, dynamic>.from(
                                                    selected,
                                                  )
                                                  ..remove('lat')
                                                  ..remove('lng');
                                            s.upsert('kandang', copy);
                                            snack(
                                              context,
                                              'Penanda ${selected['nama']} dihapus.',
                                            );
                                          },
                                    icon: const Icon(
                                      Icons.location_off_outlined,
                                      size: 17,
                                    ),
                                    label: const XText(
                                      'Hapus penanda',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                if (list.isEmpty)
                  const XText(
                    'Belum ada kandang. Tambahkan kandang dulu.',
                    style: TextStyle(color: kMuted),
                  )
                else
                  SizedBox(
                    height: 58,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final e = list[i];
                        final active = '${e['id']}' == '${selected?['id']}';
                        return InkWell(
                          onTap: () => _focus(e),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 148,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? kGreen.withValues(alpha: 0.12)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: active
                                    ? kGreen
                                    : const Color(0xFFD8E2D8),
                                width: active ? 1.6 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  pointOf(e) == null
                                      ? Icons.location_off_outlined
                                      : Icons.place,
                                  color: pointOf(e) == null ? kMuted : kGreen,
                                  size: 20,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      XText(
                                        '${e['nama']}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13,
                                        ),
                                      ),
                                      XText(
                                        pointOf(e) == null
                                            ? 'Belum ditandai'
                                            : kandangLocked(e)
                                            ? 'Terkunci'
                                            : 'Terbuka',
                                        maxLines: 1,
                                        style: const TextStyle(
                                          color: kMuted,
                                          fontSize: 11.5,
                                        ),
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
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- QRIS manual ----------
Future<String?> pickImageBase64(BuildContext c, {int maxSide = 1024}) async {
  final act = await showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: const XText('Pilih gambar'),
      content: const XText('Ambil dari galeri atau kamera.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const XText('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'kamera'),
          child: const XText('Kamera'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, 'galeri'),
          child: const XText('Galeri'),
        ),
      ],
    ),
  );
  if (act == null || !c.mounted) return null;
  try {
    return await _fileChannel.invokeMethod<String>('pickImage', {
      'source': act,
      'maxSide': maxSide,
    });
  } on MissingPluginException {
    if (c.mounted) {
      snack(c, 'Galeri/kamera hanya tersedia di aplikasi Android XeraFarm.');
    }
    return null;
  } on PlatformException catch (e) {
    if (c.mounted) snack(c, 'Gagal mengambil gambar: ${e.message ?? e.code}');
    return null;
  }
}

Widget qrisImage(Store s, {double size = 280}) {
  final b64 = '${s.db.farm['qrisBase64'] ?? ''}';
  if (b64.isEmpty) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: kBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kMuted.withValues(alpha: 0.4)),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.qr_code_2_outlined, size: 64, color: kMuted),
          SizedBox(height: 10),
          XText(
            'QRIS belum diunggah',
            style: TextStyle(color: kMuted, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
  return ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: Image.memory(
      base64Decode(b64),
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const XText('Gambar QRIS tidak terbaca.'),
    ),
  );
}

Future<void> showQrisDialog(
  BuildContext c,
  Store s, {
  double? total,
}) => showDialog<void>(
  context: c,
  builder: (ctx) => AlertDialog(
    title: const XText('Bayar dengan QRIS'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          qrisImage(s, size: 270),
          const SizedBox(height: 12),
          XText(
            '${s.db.farm['qrisName'] ?? s.db.farm['nama']}',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          ),
          if (total != null)
            XText(
              'Total: ${rp(total)}',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 18,
                color: kGreenDark,
              ),
            ),
          const SizedBox(height: 6),
          const XText(
            'Pembeli memindai QRIS ini dari aplikasi bank/e-wallet. '
            'Setelah berhasil, simpan transaksi dan lampirkan bukti bila ada.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kMuted, fontSize: 12.5),
          ),
        ],
      ),
    ),
    actions: [
      FilledButton(
        onPressed: () => Navigator.pop(ctx),
        child: const XText('Selesai'),
      ),
    ],
  ),
);

class QrisPage extends StatelessWidget {
  const QrisPage({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) {
    final s = store;
    if (!s.can('qris')) {
      return RestrictedPage(title: 'QRIS', role: s.effectiveRole);
    }
    final canEdit = s.canEdit('qris');
    final has = '${s.db.farm['qrisBase64'] ?? ''}'.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const XText('QRIS pembayaran')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Center(child: qrisImage(s)),
                  const SizedBox(height: 14),
                  XText(
                    '${s.db.farm['qrisName'] ?? s.db.farm['nama']}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const XText(
                    'QRIS manual milik peternakan. Uang masuk langsung ke '
                    'rekening/e-wallet pemilik QRIS, XeraFarm tidak menahan dana.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kMuted, height: 1.45),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (has)
            FilledButton.icon(
              onPressed: () => showQrisDialog(context, s),
              icon: const Icon(Icons.qr_code_2_outlined),
              label: const XText('Tampilkan besar ke pembeli'),
            ),
          if (canEdit) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final b64 = await pickImageBase64(context, maxSide: 1200);
                if (b64 == null || b64.isEmpty || !context.mounted) return;
                final nameC = TextEditingController(
                  text: '${s.db.farm['qrisName'] ?? s.db.farm['nama']}',
                );
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const XText('Nama penerima QRIS'),
                    content: TextField(
                      controller: nameC,
                      decoration: InputDecoration(
                        labelText: tx('Nama yang tampil di QRIS'),
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const XText('Batal'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const XText('Simpan QRIS'),
                      ),
                    ],
                  ),
                );
                if (ok != true || !context.mounted) return;
                s.db.farm['qrisBase64'] = b64;
                s.db.farm['qrisName'] = nameC.text.trim();
                s.db.farm['updatedAt'] = DateTime.now().toIso8601String();
                await s.save();
                if (context.mounted) snack(context, 'QRIS tersimpan.');
              },
              icon: const Icon(Icons.upload_outlined),
              label: XText(has ? 'Ganti gambar QRIS' : 'Unggah gambar QRIS'),
            ),
            if (has) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: kRed),
                onPressed: () async {
                  if (await confirmDelete(context, 'Gambar QRIS')) {
                    s.db.farm.remove('qrisBase64');
                    s.db.farm.remove('qrisName');
                    await s.save();
                    if (context.mounted) snack(context, 'QRIS dihapus.');
                  }
                },
                icon: const Icon(Icons.delete_outline),
                label: const XText('Hapus QRIS'),
              ),
            ],
          ] else
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: XText(
                'Kasir bisa menampilkan QRIS ini. Mengganti QRIS hanya Pemilik/Admin.',
                textAlign: TextAlign.center,
                style: TextStyle(color: kMuted, fontSize: 12.5),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------- Notifikasi ----------
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.store});
  final Store store;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  String? status;
  Future<void> apply() async {
    final granted = await NotifService.requestPermission();
    final n = await NotifService.scheduleAll(widget.store);
    setState(
      () => status = granted
          ? '$n pengingat dijadwalkan di HP ini.'
          : 'Izin notifikasi belum diberikan. $n pengingat disiapkan; '
                'izinkan notifikasi XeraFarm di pengaturan Android agar muncul.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final schedule = s.notificationSchedule();
    return Scaffold(
      appBar: AppBar(title: const XText('Notifikasi pengingat')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const XText(
                    'Jadwal vaksin & obat',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const XText(
                    'Sehari sebelum pukul 07.00 dan hari H pukul 06.00',
                  ),
                  value: s.notifVaksin,
                  onChanged: (v) {
                    s.notifVaksin = v;
                    s._persistSettings();
                    s.touch();
                    NotifService.scheduleAll(s);
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const XText(
                    'Stok menipis',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const XText(
                    'Besok pukul 07.00 untuk barang di bawah stok minimum',
                  ),
                  value: s.notifStok,
                  onChanged: (v) {
                    s.notifStok = v;
                    s._persistSettings();
                    s.touch();
                    NotifService.scheduleAll(s);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: apply,
            icon: const Icon(Icons.notifications_active_outlined),
            label: const XText('Aktifkan & jadwalkan ulang'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              await NotifService.requestPermission();
              final ok = await NotifService.showNow(
                'XeraFarm',
                'Notifikasi pengingat aktif di HP ini.',
              );
              setState(
                () => status = ok
                    ? 'Notifikasi uji dikirim. Cek panel notifikasi HP.'
                    : 'Notifikasi uji tidak terkirim. Periksa izin notifikasi Android.',
              );
            },
            icon: const Icon(Icons.send_outlined),
            label: const XText('Kirim notifikasi uji'),
          ),
          if (status != null) ...[
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline, color: kGreen),
                title: XText(status!),
              ),
            ),
          ],
          const SectionTitle('Pengingat terjadwal'),
          if (schedule.isEmpty)
            const EmptyState(
              icon: Icons.notifications_off_outlined,
              text: 'Belum ada pengingat mendatang. Tambahkan jadwal vaksin atau periksa stok gudang.',
            )
          else
            Card(
              child: Column(
                children: [
                  for (final n in schedule.take(20))
                    ListTile(
                      leading: const Icon(Icons.alarm_outlined, color: kGreen),
                      title: XText(
                        '${n['title']}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: XText(
                        '${dateShortId(isoOf(DateTime.fromMillisecondsSinceEpoch(iv(n['atMillis']))))} '
                        'pukul ${DateTime.fromMillisecondsSinceEpoch(iv(n['atMillis'])).hour.toString().padLeft(2, '0')}.00\n${n['body']}',
                      ),
                      isThreeLine: true,
                    ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          const XText(
            'Notifikasi berjalan lokal di Android tanpa server. Waktu '
            'kemunculan bisa bergeser beberapa menit mengikuti hemat '
            'baterai Android.',
            style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.45),
          ),
        ],
      ),
    );
  }
}

// ---------- Barcode ----------
// v1.3.7: mobile_scanner diganti flutter_zxing (camera + ZXing-C++).
// mobile_scanner gagal di HP pengguna dengan genericError
// "Attempt to invoke virtual method java.lang.Class
// java.lang.Object.getClass() on a null object reference" dari CameraX
// ML Kit-nya; jalur kamera flutter_zxing berbeda sama sekali.
class BarcodeScannerPage extends StatefulWidget {
  const BarcodeScannerPage({super.key});
  @override
  State<BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<BarcodeScannerPage>
    with WidgetsBindingObserver {
  bool done = false;
  bool checking = true;
  bool granted = false;
  bool asking = false;
  String? cameraError;
  int scannerKey = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _requestCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    done = true;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !done && !asking && !granted) {
      _checkCamera();
    }
  }

  Future<bool> _permissionStatus() async {
    try {
      return await _fileChannel.invokeMethod<bool>('cameraPermissionStatus') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _checkCamera() async {
    final ok = await _permissionStatus();
    if (!mounted) return;
    setState(() {
      checking = false;
      granted = ok;
      if (ok) cameraError = null;
    });
  }

  Future<void> _requestCamera() async {
    if (asking) return;
    setState(() {
      asking = true;
      checking = true;
      cameraError = null;
    });
    var ok = await _permissionStatus();
    if (!ok) {
      try {
        ok =
            await _fileChannel.invokeMethod<bool>('requestCameraPermission') ??
            false;
      } catch (e) {
        if (mounted) setState(() => cameraError = '$e');
      }
    }
    if (!mounted) return;
    setState(() {
      asking = false;
      checking = false;
      granted = ok;
    });
  }

  void _retryCamera() {
    setState(() {
      cameraError = null;
      scannerKey++;
    });
  }

  Future<void> _openSettings() async {
    try {
      await _fileChannel.invokeMethod<bool>('openAppSettings');
    } catch (_) {}
  }

  Widget _messageView({required String text, required bool permission}) =>
      Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                size: 52,
                color: kMuted,
              ),
              const SizedBox(height: 12),
              XText(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: kMuted, height: 1.45),
              ),
              const SizedBox(height: 16),
              if (checking && permission)
                const CircularProgressIndicator()
              else ...[
                FilledButton.icon(
                  onPressed: permission ? _requestCamera : _retryCamera,
                  icon: Icon(
                    permission ? Icons.photo_camera_outlined : Icons.refresh,
                  ),
                  label: XText(permission ? 'Izinkan kamera' : 'Coba lagi'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _openSettings,
                  icon: const Icon(Icons.settings_outlined),
                  label: const XText('Buka pengaturan'),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => Navigator.pop(context, ''),
                  icon: const Icon(Icons.keyboard_outlined),
                  label: const XText('Ketik manual'),
                ),
              ],
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const XText('Pindai barcode'),
      actions: [
        IconButton(
          tooltip: tx('Ketik manual'),
          icon: const Icon(Icons.keyboard_outlined),
          onPressed: () => Navigator.pop(context, ''),
        ),
      ],
    ),
    body: !granted
        ? _messageView(
            permission: true,
            text: checking
                ? 'Meminta izin kamera...'
                : 'Izin kamera belum diberikan. Izinkan kamera untuk '
                      'memindai barcode, atau ketik kodenya manual.',
          )
        : cameraError != null
        ? _messageView(
            permission: false,
            text:
                'Kamera tidak bisa dipakai untuk memindai ($cameraError). '
                'Coba lagi, periksa izin kamera, atau ketik kode manual.',
          )
        : Stack(
            children: [
              ReaderWidget(
                key: ValueKey(scannerKey),
                codeFormat: Format.any,
                tryHarder: true,
                cropPercent: 0.8,
                scanDelay: const Duration(milliseconds: 300),
                resolution: ResolutionPreset.high,
                lensDirection: CameraLensDirection.back,
                showScannerOverlay: false,
                showFlashlight: true,
                showToggleCamera: false,
                showGallery: false,
                loading: const ColoredBox(
                  color: Colors.black,
                  child: Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                ),
                onControllerCreated: (controller, error) {
                  if (error != null && mounted && !done) {
                    setState(() => cameraError = '$error');
                  }
                },
                onScan: (code) {
                  if (done) return;
                  final v = code.text?.trim() ?? '';
                  if (code.isValid && v.isNotEmpty) {
                    done = true;
                    Navigator.pop(context, v);
                  }
                },
              ),
              Center(
                child: IgnorePointer(
                  child: Container(
                    width: 270,
                    height: 170,
                    decoration: BoxDecoration(
                      border: Border.all(color: kYellow, width: 3),
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
              const Positioned(
                left: 20,
                right: 20,
                bottom: 28,
                child: IgnorePointer(
                  child: XText(
                    'Arahkan kamera ke barcode produk',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(blurRadius: 8, color: Colors.black)],
                    ),
                  ),
                ),
              ),
            ],
          ),
  );
}

/// Pindai kamera, fallback ketik manual. Null = batal.
Future<String?> scanOrTypeBarcode(BuildContext c) async {
  final scanned = await Navigator.of(
    c,
  ).push<String>(MaterialPageRoute(builder: (_) => const BarcodeScannerPage()));
  if (scanned == null) return null;
  if (scanned.isNotEmpty) return scanned;
  if (!c.mounted) return null;
  final ctrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: const XText('Ketik kode barcode'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: TextInputType.text,
        decoration: InputDecoration(
          labelText: tx('Kode barcode'),
          hintText: tx('Contoh: 8991234567890'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const XText('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const XText('Pakai kode'),
        ),
      ],
    ),
  );
  if (ok != true || ctrl.text.trim().isEmpty) return null;
  return ctrl.text.trim();
}

// ---------- Sinkron Supabase ----------
class SyncPage extends StatefulWidget {
  const SyncPage({super.key, required this.store});
  final Store store;
  @override
  State<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends State<SyncPage> {
  final server = DeviceServer();
  bool busy = false;
  String? status;
  @override
  void initState() {
    super.initState();
    server.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> run(Future<String?> Function() fn, String ok) async {
    setState(() {
      busy = true;
      status = null;
    });
    final err = await fn();
    if (mounted) {
      setState(() {
        busy = false;
        status = err ?? ok;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    if (!s.can('sync')) {
      return RestrictedPage(title: 'Sinkron Supabase', role: s.effectiveRole);
    }
    return Scaffold(
      appBar: AppBar(title: const XText('Sinkron Supabase')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            child: ListTile(
              leading: Icon(
                server.signedIn
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
                color: server.signedIn ? kGreen : kMuted,
                size: 30,
              ),
              title: XText(
                server.signedIn
                    ? 'Masuk server: ${server.serverEmail}'
                    : 'Server belum tersambung',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              subtitle: XText(
                s.lastSyncAt == null
                    ? 'Data saat ini tersimpan lokal di HP ini.'
                    : 'Terakhir sinkron: ${s.lastSyncAt}',
              ),
            ),
          ),
          if (status != null) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline, color: kGreen),
                title: XText(status!),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (!server.signedIn)
            FilledButton.icon(
              onPressed: () =>
                  pushPage(context, s, () => DevicesPage(store: s)),
              icon: const Icon(Icons.link_outlined),
              label: const XText('Sambungkan Supabase dulu'),
            )
          else ...[
            FilledButton.icon(
              onPressed: busy
                  ? null
                  : () => run(
                      () => server.syncNow(s),
                      'Sinkron selesai. Data lokal dan server sudah digabung.',
                    ),
              icon: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_sync_outlined),
              label: const XText('Sinkron sekarang (kirim + ambil)'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => run(
                            () => server.pushFarm(s),
                            'Data lokal terkirim ke server.',
                          ),
                    icon: const Icon(Icons.cloud_upload_outlined),
                    label: const XText('Kirim saja'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => run(
                            () => server.pullFarm(s),
                            'Data server diambil dan digabung.',
                          ),
                    icon: const Icon(Icons.cloud_download_outlined),
                    label: const XText('Ambil saja'),
                  ),
                ),
              ],
            ),
          ],
          const SectionTitle('Cara kerja'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: XText(
                'Data kandang, produksi, gudang, POS, jurnal, anggota, dan '
                'modul lain dikirim sebagai baris per data ke tabel '
                'farm_records Supabase, dilindungi RLS berdasarkan peran. '
                'Bila data yang sama diubah di dua HP, yang paling baru '
                'menang. Penghapusan ikut terkirim.\n\n'
                'Server Supabase harus dibuat dan migration dijalankan '
                'dulu oleh pemilik (lihat backend/README.md). Tanpa server, '
                'semua fitur tetap jalan lokal/offline.',
                style: TextStyle(height: 1.55),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Langganan Bisnis ----------
class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key, required this.store});
  final Store store;
  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  Future<void> configureGateway() async {
    final s = widget.store;
    final cur = s.user?['gateway'] is Map
        ? Map<String, dynamic>.from(s.user!['gateway'] as Map)
        : <String, dynamic>{};
    var provider = '${cur['provider'] ?? 'Midtrans'}';
    final urlC = TextEditingController(text: '${cur['checkoutUrl'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const XText('Konfigurasi payment gateway'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final p in const ['Midtrans', 'Xendit'])
                      ChoiceChip(
                        label: XText(p),
                        selected: provider == p,
                        onSelected: (_) => setLocal(() => provider = p),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: urlC,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: tx('Tautan checkout / payment link'),
                    hintText: tx('https://...'),
                    helperText: tx(
                      'Dari dashboard Midtrans/Xendit milik pemilik. '
                      'Jangan masukkan server key ke aplikasi.',
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const XText('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const XText('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    s.saveAccountField('gateway', {
      'provider': provider,
      'checkoutUrl': urlC.text.trim(),
    });
    snack(context, 'Konfigurasi gateway tersimpan di perangkat ini.');
  }

  Future<void> checkout(String plan) async {
    final s = widget.store;
    final gw = s.user?['gateway'] is Map
        ? Map<String, dynamic>.from(s.user!['gateway'] as Map)
        : <String, dynamic>{};
    final url = '${gw['checkoutUrl'] ?? ''}'.trim();
    if (url.isEmpty) {
      snack(
        context,
        'Isi tautan checkout Midtrans/Xendit dulu di Konfigurasi gateway.',
      );
      await configureGateway();
      return;
    }
    final order = s.startCheckout(plan, '${gw['provider'] ?? 'Midtrans'}', url);
    final sep = url.contains('?') ? '&' : '?';
    final full =
        '$url${sep}order_id=${order['orderId']}&plan=${Uri.encodeComponent(plan)}';
    try {
      await _fileChannel.invokeMethod<bool>('openUrl', {'url': full});
    } on MissingPluginException {
      await Clipboard.setData(ClipboardData(text: full));
      if (mounted) snack(context, 'Tautan checkout tersalin: $full');
    } on PlatformException {
      await Clipboard.setData(ClipboardData(text: full));
      if (mounted) snack(context, 'Tautan checkout tersalin.');
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    if (!s.can('langganan')) {
      return RestrictedPage(title: 'Langganan Bisnis', role: s.effectiveRole);
    }
    final gw = s.user?['gateway'] is Map
        ? Map<String, dynamic>.from(s.user!['gateway'] as Map)
        : <String, dynamic>{};
    final sub = s.subscription;
    Widget planCard(
      String name,
      String desc,
      List<String> features,
      bool current,
      VoidCallback? onTap,
      String button,
    ) => Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: XText(
                    name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (current) const ChipTag('Paket saat ini'),
              ],
            ),
            const SizedBox(height: 4),
            XText(desc, style: const TextStyle(color: kMuted, height: 1.45)),
            const SizedBox(height: 12),
            for (final f in features)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: kGreen,
                      size: 19,
                    ),
                    const SizedBox(width: 9),
                    Expanded(child: XText(f)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(onPressed: onTap, child: XText(button)),
          ],
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const XText('Langganan Bisnis')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            color: kGreen,
            child: ListTile(
              leading: const Icon(
                Icons.workspace_premium_outlined,
                color: kYellow,
                size: 32,
              ),
              title: const XText(
                'Status langganan',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
              subtitle: XText(
                s.subscriptionActive
                    ? 'Bisnis aktif (terkonfirmasi gateway)'
                    : s.subscriptionStatus,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ),
          if (sub.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.receipt_long_outlined, color: kGreen),
                title: XText(
                  '${sub['plan'] ?? '-'} via ${sub['provider'] ?? '-'}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: XText(
                  'Order ${sub['orderId'] ?? '-'}\n${sub['status'] ?? ''}',
                ),
                isThreeLine: true,
              ),
            ),
          ],
          const SizedBox(height: 16),
          planCard(
            'Gratis',
            'Untuk satu peternakan, semua pencatatan lokal/offline.',
            const [
              'Kandang, produksi, kesehatan, gudang, POS, jurnal, laporan',
              'Peran dan undangan lokal di satu perangkat',
              'QRIS manual, barcode, denah, notifikasi lokal',
            ],
            !s.subscriptionActive,
            null,
            'Sedang dipakai',
          ),
          const SizedBox(height: 14),
          planCard(
            'Bisnis',
            'Untuk tim multi-HP. Harga paket diatur pemilik di dashboard '
                'Midtrans/Xendit dan tampil di halaman checkout gateway.',
            const [
              'Sinkron data antar HP lewat Supabase',
              'Undangan karyawan antar HP dengan peran',
              'Status pembayaran terkonfirmasi webhook gateway ke Supabase',
            ],
            s.subscriptionActive,
            s.subscriptionActive ? null : () => checkout('Bisnis'),
            s.subscriptionActive
                ? 'Bisnis aktif'
                : 'Checkout Bisnis via ${gw['provider'] ?? 'Midtrans/Xendit'}',
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: configureGateway,
            icon: const Icon(Icons.settings_outlined),
            label: XText(
              '${gw['checkoutUrl'] ?? ''}'.isEmpty
                  ? 'Konfigurasi gateway (Midtrans/Xendit)'
                  : 'Gateway: ${gw['provider']} - ubah tautan checkout',
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final server = DeviceServer();
              await server.load();
              if (!server.signedIn) {
                if (context.mounted) {
                  snack(
                    context,
                    'Belum ada konfirmasi server. Sambungkan Supabase dan '
                    'webhook gateway dulu; status tidak diubah manual.',
                  );
                }
                return;
              }
              final err = await server.refreshSubscription(s);
              if (context.mounted) {
                snack(
                  context,
                  err ??
                      (s.subscriptionActive
                          ? 'Langganan Bisnis terkonfirmasi aktif.'
                          : 'Server belum mencatat pembayaran terkonfirmasi.'),
                );
                setState(() {});
              }
            },
            icon: const Icon(Icons.refresh),
            label: const XText('Cek status dari server'),
          ),
          const SizedBox(height: 12),
          const XText(
            'Jujur: tombol checkout hanya membuka tautan pembayaran milik '
            'pemilik. Langganan dianggap aktif hanya setelah webhook '
            'Midtrans/Xendit mengonfirmasi ke Supabase. Aplikasi tidak '
            'pernah menandai pembayaran berhasil sendiri.',
            style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.5),
          ),
        ],
      ),
    );
  }
}
