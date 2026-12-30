import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xerafarm/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('v1.3.8 tema liquid glass pilihan tersimpan', () {
    final src = File('lib/main.dart').readAsStringSync();
    expect(src, contains("xf_theme_style"));
    expect(src, contains('LiquidGlassBackground'));
    expect(src, contains('BackdropFilter'));
    expect(src, contains("label: const XText('Liquid Glass')"));
    expect(src, contains("label: const XText('Klasik')"));
  });
  testWidgets('v1.3.8 liquid glass screenshot', (tester) async {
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
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: 'Roboto',
          scaffoldBackgroundColor: Colors.transparent,
          cardTheme: CardThemeData(
            color: Colors.white.withValues(alpha: 0.55),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.7)),
            ),
          ),
        ),
        builder: (c, child) => LiquidGlassBackground(child: child!),
        home: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: kGreen.withValues(alpha: 0.78),
            foregroundColor: Colors.white,
            title: const Text('XeraFarm'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Tema Liquid Glass',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: kInk,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Blur transparan, kartu kaca di atas gradien.',
                style: TextStyle(color: kMuted),
              ),
              const SizedBox(height: 16),
              for (final t in [
                'Produksi telur hari ini',
                'Stok pakan',
                'Penjualan POS',
                'Jurnal keuangan',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.egg_outlined, color: kGreen),
                      title: Text(
                        t,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text('Kartu transparan blur'),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ),
                ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            backgroundColor: Colors.white.withValues(alpha: 0.65),
            selectedIndex: 0,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: Icon(Icons.agriculture_outlined),
                label: 'Operasional',
              ),
              NavigationDestination(
                icon: Icon(Icons.warehouse_outlined),
                label: 'Gudang',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                label: 'Akun',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tema Liquid Glass'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/v138-liquid.png'),
    );
  });
}
