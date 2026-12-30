import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

void main() {
  test('ringkasan stok masuk keluar sisa nilai + filter tanggal', () {
    final s = Store();
    final semua = s.ringkasanStok();
    final pakan = semua.firstWhere((g) => g['nama'] == 'Pakan layer');
    expect(pakan['masuk'], 500);
    expect(pakan['keluar'], 118);
    expect(pakan['sisa'], 1850);
    expect(pakan['nilaiSisa'], 1850 * 7200);
    // filter hari ini saja: masuk pakan kemarin tidak ikut
    final hariIni = s.ringkasanStok(dari: todayIso(), sampai: todayIso());
    final p2 = hariIni.firstWhere((g) => g['nama'] == 'Pakan layer');
    expect(p2['masuk'], 0);
    expect(p2['keluar'], 118);
    expect(p2['sisa'], 1850, reason: 'sisa adalah stok saat ini');
  });

  test('jurnal pemasukan pengeluaran laba rugi arus kas + filter', () {
    final s = Store();
    final r = s.ringkasanJurnal();
    expect(r['pemasukan'], s.jurnalTotal('Pemasukan'));
    expect(r['pengeluaran'], s.jurnalTotal('Pengeluaran'));
    expect(r['labaRugi'], r['pemasukan']! - r['pengeluaran']!);
    expect(r['arusKasNeto'], r['labaRugi']);
    expect(r['saldoAkhir'], r['labaRugi']);
    final hariIni = s.ringkasanJurnal(dari: todayIso(), sampai: todayIso());
    expect(hariIni['pemasukan'], 1750000);
    expect(hariIni['pengeluaran'], 0);
    expect(hariIni['saldoAwal'], r['labaRugi']! - 1750000);
    expect(hariIni['saldoAkhir'], r['labaRugi']);
  });

  test('mutasi manual mengubah sisa stok dan bisa dibalik', () {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    final sebelum = dv(
      s.of('gudang').firstWhere((g) => g['nama'] == 'Pakan layer')['stok'],
    );
    final mutasi = {
      'id': 'uji-mutasi',
      'tanggal': todayIso(),
      'barang': 'Pakan layer',
      'jenis': 'Keluar',
      'jumlah': 50,
      'satuan': 'kg',
      'hargaSatuan': 7200,
      'keterangan': 'uji',
    };
    s.upsert('stokMutasi', mutasi);
    s.applyMutasi(mutasi, 1);
    expect(
      dv(s.of('gudang').firstWhere((g) => g['nama'] == 'Pakan layer')['stok']),
      sebelum - 50,
    );
    s.applyMutasi(mutasi, -1);
    expect(
      dv(s.of('gudang').firstWhere((g) => g['nama'] == 'Pakan layer')['stok']),
      sebelum,
    );
  });

  test('ekspor laporan terfilter memuat ringkasan gudang dan jurnal', () {
    final s = Store();
    final csv = exportCsv(s, dari: todayIso(), sampai: todayIso());
    expect(csv, contains('RINGKASAN GUDANG'));
    expect(csv, contains('RINGKASAN JURNAL'));
    expect(csv, contains('Laba rugi'));
    expect(csv, contains('Arus kas neto'));
    expect(csv, contains('TOTAL NILAI SISA STOK'));
    final pdf = exportPdf(s, dari: todayIso(), sampai: todayIso());
    final text = String.fromCharCodes(pdf);
    expect(text, contains('GUDANG: STOK MASUK, KELUAR, SISA, NILAI'));
    expect(
      text,
      contains('JURNAL: PEMASUKAN, PENGELUARAN, LABA RUGI, ARUS KAS'),
    );
    final xlsx = exportXlsx(s, dari: todayIso(), sampai: todayIso());
    expect(xlsx.sublist(0, 2), [0x50, 0x4B]);
  });

  testWidgets('halaman laporan lengkap dan mutasi tampil, filter bekerja', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = Store();
    await s.load();
    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: s,
          builder: (_, _) => LaporanPage(store: s),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Filter tanggal'), findsOneWidget);
    expect(find.text('Excel'), findsOneWidget);
    await tester.tap(find.text('7 hari'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Gudang: stok masuk, keluar, sisa, nilai'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Total nilai sisa stok'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Arus kas'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Saldo akhir periode'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: s,
          builder: (_, _) => MutasiStokPage(store: s),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Total nilai sisa stok'), findsOneWidget);
    expect(find.textContaining('Keluar - Pakan layer'), findsWidgets);
  });
}
