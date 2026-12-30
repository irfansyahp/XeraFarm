import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

Future<void> load(String family, String path) async {
  final loader = FontLoader(family)
    ..addFont(
      Future.value(ByteData.sublistView(await File(path).readAsBytes())),
    );
  await loader.load();
}

void main() {
  testWidgets('screenshot login register dashboard no tofu', (tester) async {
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
      // Material icons font from flutter cache
      final home = Platform.environment['HOME']!;
      await load(
        'MaterialIcons',
        '$home/workspace/tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
    });
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(debugShowCheckedModeBanner: false, home: SplashPage()),
    );
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(MaterialApp));
      await precacheImage(const AssetImage('assets/logo-full-small.png'), ctx);
    });
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/splash.png'),
    );
    await tester.pumpWidget(const XeraFarmApp());
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(MaterialApp));
      await precacheImage(const AssetImage('assets/logo-full-small.png'), ctx);
      await precacheImage(const AssetImage('assets/logo-mark-light.png'), ctx);
    });
    await tester.pump();
    expect(find.text('Selamat datang kembali'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/login.png'),
    );
    await tester.tap(find.text('Daftar'));
    await tester.pump(const Duration(milliseconds: 800));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/register.png'),
    );
    // fill register to reach dashboard
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Irfan');
    await tester.enterText(fields.at(1), 'irfan@xerafarm.id');
    await tester.enterText(fields.at(2), 'Peternakan Berkah');
    await tester.enterText(fields.at(3), 'rahasia123');
    await tester.enterText(fields.at(4), 'rahasia123');
    await tester.ensureVisible(find.text('Daftar dan mulai'));
    await tester.tap(find.text('Daftar dan mulai'));
    await tester.pump(const Duration(milliseconds: 800));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/dashboard.png'),
    );
    expect(find.text('Tanya AI'), findsOneWidget);
    for (final tab in ['Operasional', 'Gudang', 'Jurnal', 'Akun']) {
      await tester.tap(find.text(tab).last);
      await tester.pump(const Duration(milliseconds: 800));
      expect(
        find.text('Tanya AI'),
        findsNothing,
        reason: 'Tanya AI tidak boleh tampil di $tab',
      );
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/akun.png'),
    );
    await tester.tap(find.text('Operasional').last);
    await tester.pump(const Duration(milliseconds: 800));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/operasional.png'),
    );
    for (final menu in [
      ('Jadwal vaksin & obat', 'jadwal'),
      ('Harga telur harian', 'harga-telur'),
      ('Hutang piutang', 'hutang-piutang'),
      ('Karyawan, absensi & tugas', 'karyawan'),
      ('Afkir & umur produksi', 'afkir'),
      ('Kalkulator untung rugi', 'kalkulator'),
      ('Ekspor & cadangan', 'ekspor'),
      ('Mutasi stok gudang', 'mutasi-stok'),
      ('Laporan lengkap', 'laporan'),
    ]) {
      await tester.scrollUntilVisible(
        find.text(menu.$1),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(
        find.ancestor(of: find.text(menu.$1), matching: find.byType(ListTile)),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/menu-${menu.$2}.png'),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Beranda').last);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.drag(
      find
          .descendant(
            of: find.byType(HomePage),
            matching: find.byType(ListView),
          )
          .first,
      const Offset(0, 3000),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.notifications_outlined).first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/peringatan.png'),
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beranda').last);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.text('Tanya AI'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/ai-panel.png'),
    );
  });
}
