import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

void main() {
  test('migrasi data v1.1.6: data lama utuh, modul baru kosong', () {
    final old = {
      'farms': [
        {
          'id': 'f1',
          'nama': 'Farm Lama',
          'pemilik': 'Irfan',
          'lokasi': 'Batam',
        },
      ],
      'activeFarmId': 'f1',
      'ai': <String, dynamic>{},
      'cols': {
        'kandang': [
          {'id': 'k1', 'farmId': 'f1', 'nama': 'Kandang A', 'populasi': 900},
        ],
        'produksi': [],
        'kesehatan': [],
        'gudang': [],
        'penjualan': [],
        'jurnal': [],
      },
    };
    final db = Db.fromJson(old);
    expect(db.farm['nama'], 'Farm Lama');
    expect(db.cols['kandang']!.single['populasi'], 900);
    for (final col in [
      'jadwal',
      'hargaTelur',
      'hutang',
      'karyawan',
      'absensi',
      'tugas',
      'afkir',
    ]) {
      expect(db.cols[col], isEmpty, reason: col);
    }
  });

  test('CRUD modul baru + logika jadwal, stok pakan, hutang, afkir', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.load();
    for (final col in [
      'jadwal',
      'hargaTelur',
      'hutang',
      'karyawan',
      'absensi',
      'tugas',
      'afkir',
    ]) {
      final before = s.of(col).length;
      expect(before, greaterThan(0), reason: 'seed $col');
      s.upsert(col, {'id': 'uji-$col', 'nama': 'Uji', 'tanggal': todayIso()});
      expect(s.of(col).length, before + 1, reason: 'tambah $col');
      s.upsert(col, {
        'id': 'uji-$col',
        'nama': 'Uji diubah',
        'tanggal': todayIso(),
      });
      expect(
        s.of(col).firstWhere((e) => e['id'] == 'uji-$col')['nama'],
        'Uji diubah',
      );
      await s.remove(col, 'uji-$col');
      expect(
        s.of(col).any((e) => e['id'] == 'uji-$col'),
        isFalse,
        reason: 'hapus $col',
      );
    }
    // jadwal due soon: seed 2 belum dalam 7 hari, 1 selesai tidak ikut
    expect(s.jadwalAkanDatang().length, 2);
    // hutang piutang sisa
    expect(s.totalBelumLunas('Piutang'), 510000);
    expect(s.totalBelumLunas('Hutang'), 3600000);
    // harga telur terbaru naik dari seed
    expect(dv(s.hargaTelurTerbaru!['hargaPerKg']), 27000);
    // umur produksi: Kandang A 38 minggu -> 20 minggu produksi
    final kA = s.of('kandang').firstWhere((e) => e['nama'] == 'Kandang A');
    expect(s.umurProduksiMinggu(kA), 20);
    expect(
      s.statusAfkir({'umurMinggu': 75, 'status': 'Produksi'}),
      'Siap afkir',
    );
    expect(
      s.statusAfkir({'umurMinggu': 38, 'status': 'Produksi'}),
      'Masih produktif',
    );
    // stok pakan threshold hari: paksa stok kecil
    final pakan = s.of('gudang').firstWhere((e) => e['kategori'] == 'Pakan');
    expect(
      s.pakanMenipis({...pakan, 'stok': 100, 'stokMin': 10, 'ambangHari': 7}),
      isTrue,
      reason: '100 kg / rata-rata >100 kg hari = di bawah ambang 7 hari',
    );
    expect(
      s.pakanMenipis({...pakan, 'stok': 5000, 'stokMin': 10, 'ambangHari': 7}),
      isFalse,
    );
  });

  test('peringatan HDP turun dan kematian naik terhitung', () {
    final s = Store();
    s.db.cols['produksi'] = [
      for (var i = 0; i < 4; i++)
        {
          'id': 'p$i',
          'farmId': s.db.activeFarmId,
          'tanggal': daysAgo(4 - i),
          'kandang': 'Kandang A',
          'telurButir': 900,
          'telurKg': 55,
          'pakanKg': 110,
          'ayamHidup': 1000,
          'mati': 0,
          'afkir': 0,
        },
      {
        'id': 'p9',
        'farmId': s.db.activeFarmId,
        'tanggal': todayIso(),
        'kandang': 'Kandang A',
        'telurButir': 700,
        'telurKg': 43,
        'pakanKg': 110,
        'ayamHidup': 1000,
        'mati': 6,
        'afkir': 0,
      },
    ];
    final jenis = s.peringatan().map((e) => e['jenis']).toList();
    expect(jenis, contains('hdp'));
    expect(jenis, contains('kematian'));
    expect(jenis, contains('jadwal'));
  });

  test('kalkulator untung rugi', () {
    final r = hitungUntungRugi(
      ayam: 1000,
      hdpPersen: 90,
      beratTelurGram: 62,
      hargaTelurPerKg: 27000,
      pakanGramPerEkor: 115,
      hargaPakanPerKg: 7200,
      biayaLainHarian: 0,
    );
    expect(r['butir'], 900);
    expect(r['telurKg'], closeTo(55.8, 0.01));
    expect(r['pendapatan'], closeTo(1506600, 1));
    expect(r['biayaPakan'], closeTo(828000, 1));
    expect(r['labaHarian'], closeTo(678600, 1));
    expect(r['bepHargaTelur'], closeTo(14838.7, 1));
  });

  test('ekspor CSV/XLSX/PDF dan backup restore JSON', () {
    final s = Store();
    final csv = exportCsv(s);
    expect(csv, contains('Harga telur'));
    expect(csv, contains('Hutang piutang'));
    expect(csv, contains(';'));
    final xlsx = exportXlsx(s);
    expect(xlsx.sublist(0, 2), [0x50, 0x4B], reason: 'tanda ZIP/XLSX');
    expect(
      utf8.decode(xlsx, allowMalformed: true),
      contains('xl/worksheets/sheet1.xml'),
    );
    expect(
      utf8.decode(xlsx, allowMalformed: true),
      contains('Laporan XeraFarm'),
    );
    final pdf = exportPdf(s);
    expect(latin1.decode(pdf.sublist(0, 8)), startsWith('%PDF-1.4'));
    expect(latin1.decode(pdf), contains('LAPORAN XERAFARM'));
    expect(latin1.decode(pdf), contains('%%EOF'));
    // backup roundtrip
    final backup = s.exportBackup();
    final s2 = Store();
    s2.db.farms.first['nama'] = 'Berubah';
    expect(s2.restoreBackup(backup), isNull);
    expect(s2.db.farm['nama'], s.db.farm['nama']);
    expect(s2.restoreBackup('bukan json'), isNotNull);
    expect(s2.restoreBackup('{"db":{"farms":[],"cols":{}}}'), isNotNull);
  });

  testWidgets('halaman modul baru tampil dan form bisa dibuka', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = Store();
    await s.load();
    final pages = <Widget>[
      JadwalPage(store: s),
      HargaTelurPage(store: s),
      HutangPage(store: s),
      KaryawanPage(store: s),
      AfkirPage(store: s),
      KalkulatorPage(store: s),
      PeringatanPage(store: s),
      EksporPage(store: s),
    ];
    for (final page in pages) {
      await tester.pumpWidget(
        MaterialApp(
          home: AnimatedBuilder(animation: s, builder: (_, _) => page),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$page');
    }
    await tester.pumpWidget(const MaterialApp(home: SplashPage()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Sistem Informasi Pencatatan Peternakan'), findsOneWidget);
    // form hutang: tambah lalu batal
    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: s,
          builder: (_, _) => HutangPage(store: s),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Piutang belum lunas'), findsOneWidget);
    await tester.tap(find.widgetWithText(FloatingActionButton, 'Catatan'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah hutang/piutang'), findsOneWidget);
    await tester.ensureVisible(find.text('Batal'));
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    // tandai lunas lewat tombol aksi
    final before = s.totalBelumLunas('Piutang');
    await tester.tap(find.byTooltip('Tandai lunas').first);
    await tester.pumpAndSettle();
    expect(s.totalBelumLunas('Piutang'), lessThan(before));
    // karyawan tab absensi dan tugas
    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: s,
          builder: (_, _) => KaryawanPage(store: s),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Absensi').first);
    await tester.pumpAndSettle();
    expect(find.text('Budi Santoso'), findsWidgets);
    await tester.tap(find.text('Tugas').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ambil telur'), findsOneWidget);
  });

  test('foto profil persist lokal dan avatar tampil', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.load();
    expect(
      s.register(
        name: 'Irfan',
        email: 'foto@example.com',
        password: 'rahasia1',
        farmName: 'Farm Foto',
      ),
      isNull,
    );
    // PNG 1x1 transparan sebagai contoh foto
    const png1x1 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=';
    s.saveAccountField('photoBase64', png1x1);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final s2 = Store();
    await s2.load();
    expect(
      s2.user?['photoBase64'],
      png1x1,
      reason: 'foto persist setelah restart',
    );
    s2.saveAccountField('photoBase64', null);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final s3 = Store();
    await s3.load();
    expect(s3.user?['photoBase64'], isNull, reason: 'hapus foto persist');
  });
}
// (tes laporan lengkap di file terpisah)
