import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => Directory.systemTemp.path,
      );

  testWidgets('v1.3.9 EN lengkap dan dialog Bahasa satu baris', (
    tester,
  ) async {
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
      farmName: 'Farm Village',
    );
    s.setLang('en');

    // Sampel dari semua area layar.
    expect(tx('Pengaturan'), 'Settings');
    expect(tx('Bahasa'), 'Language');
    expect(tx('Mode gelap'), 'Dark mode');
    expect(tx('Kandang'), isNot('Kandang'));
    expect(tx('Produksi harian'), isNot('Produksi harian'));
    expect(tx('Penjualan (POS)'), isNot('Penjualan (POS)'));
    expect(tx('Jurnal'), isNot('Jurnal'));
    expect(tx('Gudang'), isNot('Gudang'));
    expect(tx('Perangkat yang masuk'), isNot('Perangkat yang masuk'));
    expect(tx('Anggota & undangan'), isNot('Anggota & undangan'));
    expect(tx('Simpan'), isNot('Simpan'));
    expect(tx('12 catatan'), contains('records'));
    expect(tx('100 ekor'), contains('birds'));
    expect(dateId('2026-12-27'), '27 December 2026');
    expect(dateShortId('2026-12-27'), 'Sun, 27 Dec 2026');

    ThemeData theme() => ThemeData(
      fontFamily: 'Roboto',
      colorScheme: ColorScheme.fromSeed(seedColor: kGreen, primary: kGreen),
      scaffoldBackgroundColor: kBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: kGreen,
        foregroundColor: Colors.white,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: EdgeInsets.zero,
      ),
    );

    Future<void> shot(Widget page, String name) async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme(),
          home: AnimatedBuilder(animation: s, builder: (_, _) => page),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    }

    await shot(Shell(store: s), 'v139-home-en');
    await shot(AkunPage(store: s), 'v139-account-en');

    // Buka dialog Pengaturan dari menu Akun.
    final settings = find.text('Settings');
    expect(settings, findsWidgets);
    await tester.ensureVisible(settings.first);
    await tester.pumpAndSettle();
    await tester.tap(settings.first);
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Dark mode'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);
    final langSize = tester.getSize(find.text('Language'));
    // Satu baris: tinggi teks tunggal, lebar cukup untuk kata utuh.
    expect(langSize.height, lessThan(30));
    expect(langSize.width, greaterThan(60));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/v139-settings-en.png'),
    );
    s.setLang('id');
  });
}
