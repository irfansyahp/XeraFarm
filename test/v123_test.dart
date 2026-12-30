import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

void main() {
  testWidgets('v1.2.3 peringatan sudah dibaca hilang', (tester) async {
    await tester.runAsync(() async {
      final roboto = FontLoader('Roboto');
      for (final f in ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold']) {
        roboto.addFont(
          Future.value(
            ByteData.sublistView(
              await File('assets/fonts/$f.ttf').readAsBytes(),
            ),
          ),
        );
      }
      await roboto.load();
      final home = Platform.environment['HOME']!;
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              await File(
                '$home/workspace/tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
              ).readAsBytes(),
            ),
          ),
        );
      await icons.load();
    });
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = Store();
    await s.load();
    s.register(
      name: 'Irfan',
      email: 'irfan@xerafarm.id',
      password: 'rahasia123',
      farmName: 'Peternakan Berkah',
    );

    Future<void> shot(Widget page, String name) async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: 'Roboto',
            colorScheme: ColorScheme.fromSeed(seedColor: kGreen),
            scaffoldBackgroundColor: kBg,
            appBarTheme: const AppBarTheme(
              backgroundColor: kGreen,
              foregroundColor: Colors.white,
            ),
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              backgroundColor: kYellow,
              foregroundColor: kInk,
            ),
            cardTheme: CardThemeData(
              color: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: kGreen.withValues(alpha: 0.10)),
              ),
              margin: EdgeInsets.zero,
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: kGreen.withValues(alpha: 0.25)),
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
          ),
          home: AnimatedBuilder(animation: s, builder: (_, _) => page),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    }

    final titles = s.peringatan().map((a) => '${a['judul']}').toList();
    expect(titles, isNotEmpty);
    s.markAlertsRead(s.peringatan());
    expect(s.unreadAlerts, isEmpty);

    await shot(GudangPage(store: s), 'v123-gudang');
    expect(find.textContaining('Peringatan stok'), findsNothing);
    expect(find.text('Sudah dibaca'), findsNothing);
    expect(find.text('Tandai dibaca'), findsNothing);

    await shot(HomePage(store: s, goTab: (_) {}), 'v123-beranda');
    for (final t in titles) {
      expect(find.text(t), findsNothing, reason: 'Beranda masih tampil $t');
    }
    expect(find.text('Sudah dibaca'), findsNothing);

    await shot(PeringatanPage(store: s), 'v123-peringatan');
    expect(
      find.text('Semua aman. Tidak ada peringatan saat ini.'),
      findsOneWidget,
    );
    for (final t in titles) {
      expect(find.text(t), findsNothing, reason: 'Peringatan masih tampil $t');
    }
    expect(find.text('Sudah dibaca'), findsNothing);
    expect(tester.takeException(), isNull);

    // Produk POS custom CRUD persist
    s.upsert('produkPos', {
      'id': 'custom-1',
      'nama': 'Telur omega',
      'label': 'Telur omega',
      'satuan': 'tray',
      'harga': 65000,
      'urutan': 99,
    });
    expect(s.produkPosUrut.any((e) => e['nama'] == 'Telur omega'), isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    final s2 = Store();
    await s2.load();
    expect(s2.produkPosUrut.any((e) => e['nama'] == 'Telur omega'), isTrue);
    await s2.remove('produkPos', 'custom-1');
    expect(s2.produkPosUrut.any((e) => e['nama'] == 'Telur omega'), isFalse);

    // ESC/POS struk + test print
    final bytes = escPosReceipt(s, s.of('penjualan').first, paperMm: 58);
    expect(bytes.sublist(0, 2), [0x1B, 0x40]);
    expect(String.fromCharCodes(bytes), contains('TOTAL'));
    expect(bytes.sublist(bytes.length - 4), [0x1D, 0x56, 0x42, 0x00]);
    expect(String.fromCharCodes(escPosTest(s)), contains('Tes cetak XeraFarm'));

    await shot(PrinterPage(store: s), 'v123-printer');
    expect(find.text('Scan Bluetooth'), findsOneWidget);
    expect(find.text('Scan USB'), findsOneWidget);
    expect(find.text('Test print'), findsOneWidget);
    s.upsert('produkPos', {
      'id': 'custom-2',
      'nama': 'Produk ketujuh',
      'label': 'Produk ketujuh',
      'satuan': 'ikat',
      'harga': 12000,
      'urutan': 100,
    });
    await shot(PenjualanPage(store: s), 'v124-pos');
    expect(find.text('Produk ketujuh'), findsNothing);
    expect(find.textContaining('Lihat semua'), findsOneWidget);
    expect(find.text('Produk custom'), findsOneWidget);
    expect(find.text('Kelola chip'), findsOneWidget);
    final customButton = find.ancestor(
      of: find.text('Produk custom'),
      matching: find.byType(OutlinedButton),
    );
    final chipButton = find.ancestor(
      of: find.text('Kelola chip'),
      matching: find.byType(OutlinedButton),
    );
    final customRect = tester.getRect(customButton);
    final chipRect = tester.getRect(chipButton);
    expect(customRect.top, chipRect.top);
    expect(customRect.height, 48);
    expect(chipRect.height, 48);
    expect(tester.getSize(find.text('Produk custom')).height, lessThan(24));
    expect(tester.getSize(find.text('Kelola chip')).height, lessThan(24));

    await tester.tap(find.textContaining('Lihat semua'));
    await tester.pumpAndSettle();
    expect(find.text('Semua produk'), findsOneWidget);
    expect(find.text('Cari produk'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'ketujuh');
    await tester.pumpAndSettle();
    expect(find.text('Produk ketujuh'), findsWidgets);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/v124-cari-produk.png'),
    );
    await tester.tap(find.text('Produk ketujuh').first);
    await tester.pumpAndSettle();
    expect(find.text('Produk ketujuh'), findsOneWidget);
  });
}
