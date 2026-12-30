import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xerafarm/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('v1.3.4 barcode minta izin kamera lalu bisa izinkan', (tester) async {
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
    var requests = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('id.irfan.xerafarm/files'), (call) async {
        if (call.method == 'cameraPermissionStatus') return granted;
        if (call.method == 'requestCameraPermission') { requests++; return granted; }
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
    expect(requests, 1);
    expect(find.textContaining('Izin kamera belum diberikan'), findsOneWidget);
    expect(find.text('Izinkan kamera'), findsOneWidget);
    expect(find.text('Buka pengaturan'), findsOneWidget);
    expect(find.text('Ketik manual'), findsWidgets);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v134-barcode-izin.png'));
    granted = true;
    await tester.tap(find.text('Izinkan kamera'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(requests, 1); // status sudah granted, tidak minta ulang
    expect(find.textContaining('Izin kamera belum diberikan'), findsNothing);
  });
}
// Denah lock/koordinat diuji di v134_denah_test.dart
