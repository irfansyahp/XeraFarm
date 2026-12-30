import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xerafarm/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('v1.3.7 barcode flutter_zxing bukan mobile_scanner', () {
    final src = File('lib/main.dart').readAsStringSync();
    final pub = File('pubspec.yaml').readAsStringSync();
    expect(pub, contains('flutter_zxing:'));
    expect(pub, isNot(contains('mobile_scanner:')));
    expect(src, contains('ReaderWidget('));
    expect(src, isNot(contains('MobileScanner(')));
    expect(src, contains('onControllerCreated'));
  });
  testWidgets('v1.3.7 barcode izin kamera', (tester) async {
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('id.irfan.xerafarm/files'),
          (call) async => false,
        );
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
        ),
        home: const BarcodeScannerPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pindai barcode'), findsOneWidget);
    expect(find.text('Izinkan kamera'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/v137-barcode.png'),
    );
  });
}
