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
  testWidgets('v1.3.1 screenshot denah kandang OSM', (tester) async {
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
          builder: (_, _) => DenahPage(store: s),
        ),
      ),
    );
    // Ubin peta tidak dimuat di tes (tanpa jaringan); UI, penanda, dan
    // atribusi tetap harus terlihat di atas latar peta.
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Lokasi saya'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap contributors'), findsWidgets);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/v131-denah.png'),
    );
  });
}
