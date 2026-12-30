import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

void main() {
  test('POS dan Jurnal per hari + ekspor per tanggal', () {
    final s = Store();
    final kemarin = daysAgo(1);
    // seed: penjualan hari ini 1.750.000, jurnal hari ini masuk 1.750.000,
    // kemarin jurnal keluar pakan 3.600.000
    expect(s.penjualanPada(todayIso()).length, 2);
    expect(s.penjualanPadaTotal(todayIso()), 1750000);
    expect(s.penjualanPada(kemarin).length, 1);
    expect(s.penjualanPadaTotal(kemarin), 1192500);
    expect(s.jurnalPadaTotal(todayIso(), 'Pemasukan'), 1750000);
    expect(s.jurnalPadaTotal(kemarin, 'Pengeluaran'), 3600000);
    expect(shiftIso(todayIso(), -1), kemarin);
    expect(shiftIso(kemarin, 1), todayIso());

    final posRows = posDayRows(s, todayIso());
    expect(posRows.expand((r) => r).join(' '), contains('Rp1.750.000'));
    final jurnalRows = jurnalDayRows(s, kemarin);
    expect(jurnalRows.expand((r) => r).join(' '), contains('Beli pakan'));
    expect(
      jurnalRows.expand((r) => r).join(' '),
      isNot(contains('Penjualan hari ini')),
    );

    for (final x in [
      exportPosDayXlsx(s, todayIso()),
      exportJurnalDayXlsx(s, kemarin),
    ]) {
      expect(x.sublist(0, 2), [0x50, 0x4B]);
      expect(utf8.decode(x, allowMalformed: true), contains('sheet1.xml'));
    }
    expect(
      latin1.decode(exportPosDayPdf(s, todayIso())),
      contains('TRANSAKSI POS XERAFARM'),
    );
    expect(
      latin1.decode(exportJurnalDayPdf(s, kemarin)),
      contains('JURNAL KEUANGAN XERAFARM'),
    );
    // ekspor lama tetap jalan
    expect(exportXlsx(s).sublist(0, 2), [0x50, 0x4B]);
    expect(latin1.decode(exportPdf(s)), contains('LAPORAN XERAFARM'));
  });

  testWidgets('POS/Jurnal pindah hari, Peringatan langsung daftar', (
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
          builder: (_, _) => PenjualanPage(store: s),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Telur per kg'), findsOneWidget);
    expect(find.text('Ayam afkir'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -1400));
    await tester.pumpAndSettle();
    expect(find.text('Ekspor Excel'), findsOneWidget);
    expect(find.text('Ekspor PDF'), findsOneWidget);
    expect(find.textContaining('Warung Bu Sari'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hari sebelumnya'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -1400));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rumah makan'), findsOneWidget);
    expect(find.textContaining('Warung Bu Sari'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: s,
          builder: (_, _) => JurnalPage(store: s),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hutang Piutang'), findsOneWidget);
    expect(find.text('Ekspor & Cadangan'), findsOneWidget);
    expect(find.text('Penjualan hari ini'), findsOneWidget);
    await tester.tap(find.byTooltip('Hari sebelumnya'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Beli pakan'), findsOneWidget);
    expect(find.text('Penjualan hari ini'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: s,
          builder: (_, _) => PeringatanPage(store: s),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('dihitung otomatis'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('tanda sudah dibaca peringatan stok persist, badge hilang', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.load();
    final stokAlerts = s
        .peringatan()
        .where((a) => a['jenis'] == 'stok')
        .toList();
    expect(stokAlerts, isNotEmpty, reason: 'seed ada stok menipis');
    final unreadBefore = s.unreadAlerts.length;
    s.markAlertsRead(stokAlerts);
    expect(s.unreadAlerts.length, unreadBefore - stokAlerts.length);
    expect(
      s.peringatan().where((a) => a['jenis'] == 'stok').every(s.isAlertRead),
      isTrue,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final s2 = Store();
    await s2.load();
    expect(
      s2.peringatan().where((a) => a['jenis'] == 'stok').every(s2.isAlertRead),
      isTrue,
      reason: 'tanda dibaca persist setelah restart',
    );
    // stok turun lagi = peringatan baru belum dibaca
    final item = s2
        .of('gudang')
        .firstWhere(
          (e) => stokAlerts.any((a) => '${a['key']}'.contains('${e['id']}')),
        );
    s2.upsert('gudang', {...item, 'stok': dv(item['stok']) - 1});
    expect(
      s2.peringatan().where((a) => a['jenis'] == 'stok' && !s2.isAlertRead(a)),
      isNotEmpty,
    );
  });
}
