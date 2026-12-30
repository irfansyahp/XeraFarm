import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // flutter_map menyimpan cache ubin lewat path_provider; di tes arahkan
  // ke folder sementara.
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => Directory.systemTemp.path,
      );
  testWidgets('v1.3.0 screenshots peran dan fitur baru', (tester) async {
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
      farmName: 'Peternakan Berkah Telur',
    );
    final (invK, _) = s.createInvite('kasir@xerafarm.id', 'kasir');
    final (invD, _) = s.createInvite('kandang@xerafarm.id', 'kandang');
    final (invA, _) = s.createInvite('admin@xerafarm.id', 'admin');
    // Kode tetap supaya golden stabil.
    invK!['code'] = 'XF-KASIR1-CONTOH';
    invD!['code'] = 'XF-KANDG1-CONTOH';
    invA!['code'] = 'XF-ADMIN1-CONTOH';

    ThemeData theme({bool dark = false}) => ThemeData(
      fontFamily: 'Roboto',
      brightness: dark ? Brightness.dark : Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: kGreen,
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      scaffoldBackgroundColor: dark ? const Color(0xFF101613) : kBg,
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? kGreenDark : kGreen,
        foregroundColor: Colors.white,
      ),
      cardTheme: CardThemeData(
        color: dark ? const Color(0xFFF7FAF5) : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? const Color(0xFF16211A) : Colors.white,
        labelTextStyle: WidgetStateProperty.all(
          TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: dark ? Colors.white : kInk,
          ),
        ),
        iconTheme: WidgetStateProperty.all(
          IconThemeData(color: dark ? Colors.white : kInk),
        ),
      ),
    );

    Future<void> shot(Widget page, String name, {bool dark = false}) async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme(dark: dark),
          home: AnimatedBuilder(animation: s, builder: (_, _) => page),
        ),
      );
      await tester.runAsync(() async {
        final ctx = tester.element(find.byType(MaterialApp));
        await precacheImage(
          const AssetImage('assets/logo-mark-light.png'),
          ctx,
        );
      });
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    }

    await shot(MembersPage(store: s), 'v130-anggota-undangan');
    await shot(DenahPage(store: s), 'v130-denah');
    await shot(QrisPage(store: s), 'v130-qris');
    await shot(SubscriptionPage(store: s), 'v130-langganan');
    await shot(SyncPage(store: s), 'v130-sinkron');
    await shot(NotificationsPage(store: s), 'v130-notifikasi');

    // Kasir
    s.logout();
    s.register(
      name: 'Kasir Satu',
      email: 'kasir@xerafarm.id',
      password: 'rahasia123',
      farmName: '',
      inviteCode: '${invK!['code']}',
    );
    await shot(Shell(store: s), 'v130-kasir-beranda');

    // Karyawan kandang
    s.logout();
    s.register(
      name: 'Penjaga Kandang',
      email: 'kandang@xerafarm.id',
      password: 'rahasia123',
      farmName: '',
      inviteCode: '${invD!['code']}',
    );
    await shot(Shell(store: s), 'v130-kandang-beranda');

    // Pemilik: mode gelap + EN
    s.logout();
    s.login('irfan@xerafarm.id', 'rahasia123');
    s.setDark(true);
    await shot(AkunPage(store: s), 'v130-akun-gelap', dark: true);
    s.setDark(false);
    s.setLang('en');
    await shot(Shell(store: s), 'v130-beranda-en');
    s.setLang('id');
  });
}
