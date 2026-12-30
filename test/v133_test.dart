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
  testWidgets('v1.3.3 foto profil hanya di Profil saya', (tester) async {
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
    final theme = ThemeData(
      fontFamily: 'Roboto',
      colorScheme: ColorScheme.fromSeed(seedColor: kGreen),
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
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: AnimatedBuilder(
          animation: s,
          builder: (_, _) => AkunPage(store: s),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    // Header Akun dan menu: tidak ada tombol/menu foto profil
    expect(find.text('Foto profil'), findsNothing);
    expect(find.text('Ganti foto profil'), findsNothing);
    expect(find.byIcon(Icons.photo_camera_outlined), findsNothing);
    expect(find.text('Profil saya'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/v133-akun.png'),
    );
    // Foto profil ada di dalam Profil saya
    await tester.tap(find.text('Profil saya'));
    await tester.pumpAndSettle();
    expect(find.text('Ganti foto profil'), findsOneWidget);
    expect(find.text('Nama lengkap'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/v133-profil.png'),
    );
    await tester.tap(find.text('Ganti foto profil'));
    await tester.pumpAndSettle();
    expect(find.text('Galeri'), findsOneWidget);
    expect(find.text('Kamera'), findsOneWidget);
  });

  testWidgets('v1.3.3 perangkat ini otomatis model OS versi', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('id.irfan.xerafarm/files'),
          (call) async => call.method == 'deviceInfo'
              ? {
                  'model': 'SM-S918B',
                  'manufacturer': 'samsung',
                  'osName': 'Android',
                  'osVersion': '15',
                  'osDetail': 'SDK 35',
                  'appVersion': '1.3.3+17',
                }
              : null,
        );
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
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: DevicesPage(store: s),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('samsung SM-S918B'), findsWidgets);
    expect(find.textContaining('OS: Android 15 (SDK 35)'), findsOneWidget);
    expect(find.textContaining('Versi aplikasi: 1.3.3+17'), findsOneWidget);
    expect(find.text('Utama'), findsOneWidget);
    expect(find.textContaining('Perangkat utama'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/v133-perangkat.png'),
    );
  });

  test(
    'v1.3.3 hanya HP utama ganti utama dan hapus perangkat lain, data bebas',
    () async {
      SharedPreferences.setMockInitialValues({
        'xf_device_id': 'hp-lain',
        'xf_primary_device_id': 'hp-utama',
      });
      final s = Store();
      await s.load();
      expect(s.isPrimaryDevice, isFalse);
      s.register(
        name: 'Irfan',
        email: 'irfan@xerafarm.id',
        password: 'rahasia123',
        farmName: 'Farm Village',
      );
      final existing = s.of('kandang').first;
      // Data tetap bisa diubah/dihapus dari HP lain.
      expect(
        s.upsert('kandang', {...existing, 'nama': 'Diubah HP lain'}),
        isTrue,
      );
      expect(s.of('kandang').first['nama'], 'Diubah HP lain');
      expect(await s.remove('kandang', '${existing['id']}'), isTrue);
      expect(s.createInvite('karyawan@email.com', 'kasir').$2, isNull);
      final server = DeviceServer();
      await server.load();
      expect(server.isPrimaryDevice, isFalse);
      expect(await server.setPrimaryDevice(), kPrimaryOnlyMsg);
      expect(await server.revokeDevice('x'), kPrimaryOnlyMsg);
      expect(await server.logoutAllServer(), kPrimaryOnlyMsg);
      kIsPrimaryDevice = true;
    },
  );
}
