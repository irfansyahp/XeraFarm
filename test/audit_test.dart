import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';
void main() {
  testWidgets('Audit semua layar dan tombol utama', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 915); tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const XeraFarmApp()); await tester.pumpAndSettle();
    // login validation + forgot
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk')); await tester.pumpAndSettle();
    expect(find.text('Email wajib diisi'), findsOneWidget);
    await tester.tap(find.text('Lupa kata sandi?')); await tester.pumpAndSettle();
    expect(find.textContaining('tersimpan lokal'), findsOneWidget);
    await tester.tap(find.text('Batal')); await tester.pumpAndSettle();
    // register
    await tester.tap(find.text('Daftar')); await tester.pumpAndSettle();
    final f = find.byType(TextFormField);
    await tester.enterText(f.at(0), 'Irfan'); await tester.enterText(f.at(1), 'i@example.com');
    await tester.enterText(f.at(2), 'Farm Uji'); await tester.enterText(f.at(3), 'rahasia1'); await tester.enterText(f.at(4), 'rahasia1');
    await tester.ensureVisible(find.text('Daftar dan mulai')); await tester.tap(find.text('Daftar dan mulai')); await tester.pumpAndSettle();
    // tabs
    for (final tab in ['Operasional','Gudang','Jurnal','Akun','Beranda']) {
      await tester.tap(find.text(tab).last); await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0,-500)); await tester.pumpAndSettle();
    }
    // subpages from home menu
    for (final menu in ['Kandang','Produksi','Kesehatan','Penjualan','Laporan','Tanya AI']) {
      await tester.ensureVisible(find.text(menu).first); await tester.pumpAndSettle();
      await tester.tap(find.text(menu).first); await tester.pumpAndSettle();
      if (menu == 'Tanya AI') {
        expect(find.byTooltip('Tutup'), findsOneWidget);
        await tester.tap(find.byTooltip('Tutup'));
        await tester.pumpAndSettle();
      } else {
        await tester.drag(find.byType(ListView).first, const Offset(0,-400)); await tester.pumpAndSettle();
        await tester.pageBack(); await tester.pumpAndSettle();
      }
    }
    // gudang add form cancel + delete cancel
    await tester.tap(find.text('Gudang').last); await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FloatingActionButton, 'Barang')); await tester.pumpAndSettle();
    expect(find.text('Tambah barang'), findsOneWidget);
    await tester.ensureVisible(find.text('Batal')); await tester.tap(find.text('Batal')); await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Hapus').last); await tester.pumpAndSettle(); await tester.tap(find.byTooltip('Hapus').last); await tester.pumpAndSettle();
    expect(find.text('Hapus data?'), findsOneWidget);
    await tester.tap(find.text('Batal')); await tester.pumpAndSettle();
    // akun logout then login wrong/right
    await tester.tap(find.text('Akun').last); await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0,1200)); await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Keluar').first); await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar').first); await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Keluar')); await tester.pumpAndSettle();
    expect(find.text('Selamat datang kembali'), findsOneWidget);
    final lf = find.byType(TextFormField);
    await tester.enterText(lf.at(0), 'i@example.com'); await tester.enterText(lf.at(1), 'salah123');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk')); await tester.pumpAndSettle();
    expect(find.text('Kata sandi salah.'), findsOneWidget);
    await tester.enterText(lf.at(1), 'rahasia1');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk')); await tester.pumpAndSettle();
    expect(find.text('Menu utama'), findsOneWidget);
  });
}
