import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xerafarm/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('v1.3.6 konfigurasi barcode 720p dan lifecycle', () {
    final src = File('lib/main.dart').readAsStringSync();
    expect(src, contains('cameraResolution: const Size(1280, 720)'));
    expect(src, contains('useNewCameraSelector: true'));
    expect(src, contains('addPostFrameCallback'));
    expect(src, contains('AppLifecycleState.inactive'));
    expect(src, contains('_retryCamera'));
  });
  testWidgets('v1.3.6 barcode izin lalu start sesudah frame', (tester) async {
    await tester.runAsync(() async {
      final roboto = FontLoader('Roboto');
      for (final f in ['Roboto-Regular','Roboto-Medium','Roboto-Bold']) {
        roboto.addFont(Future.value(ByteData.sublistView(await File('assets/fonts/$f.ttf').readAsBytes())));
      }
      await roboto.load();
      final home = Platform.environment['HOME']!;
      final icons = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(await File('$home/workspace/tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytes())));
      await icons.load();
    });
    var granted = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('id.irfan.xerafarm/files'), (call) async {
        if (call.method == 'cameraPermissionStatus') return granted;
        if (call.method == 'requestCameraPermission') return granted;
        return null;
      });
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Roboto', colorScheme: ColorScheme.fromSeed(seedColor: kGreen), scaffoldBackgroundColor: kBg,
        appBarTheme: const AppBarTheme(backgroundColor: kGreen, foregroundColor: Colors.white)),
      home: const BarcodeScannerPage(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Izinkan kamera'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v136-barcode.png'));
    granted = true;
    await tester.tap(find.text('Izinkan kamera'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Izin kamera belum diberikan'), findsNothing);
  });
}
