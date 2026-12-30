import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

void main() {
  testWidgets('screenshot v1.2.1 POS Jurnal Perangkat', (tester) async {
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

    await shot(PenjualanPage(store: s), 'v121-pos');
    await shot(JurnalPage(store: s), 'v121-jurnal');
    await shot(DevicesPage(store: s), 'v121-perangkat');
    await shot(PeringatanPage(store: s), 'v121-peringatan');
  });

  test('konfigurasi perangkat Supabase siap sambung', () {
    expect(
      normalizeSupabaseUrl('https://abc.supabase.co///'),
      'https://abc.supabase.co',
    );
    final payload = devicePayload(
      deviceId: 'xf-1',
      deviceName: ' HP Irfan ',
      platform: 'android',
    );
    expect(payload['p_device_name'], 'HP Irfan');
    expect(payload['p_app_version'], '1.3.1+15');
    final server = DeviceServer();
    expect(server.configured, isFalse);
    expect(server.signedIn, isFalse);
  });
}
