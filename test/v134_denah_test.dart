import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'), (call) async => Directory.systemTemp.path);
  test('parse koordinat lat lng', () {
    expect(parseLatLngInput('1.1305','104.0495'), const LatLng(1.1305,104.0495));
    expect(parseLatLngInput('1.1305, 104.0495',''), const LatLng(1.1305,104.0495));
    expect(parseLatLngInput('91','104'), isNull);
    expect(parseLatLngInput('abc','104'), isNull);
    expect(kandangLocked({}), isTrue);
    expect(kandangLocked({'lokasiTerkunci': false}), isFalse);
  });
  testWidgets('denah terkunci tidak bisa geser, buka kunci lalu input koordinat', (tester) async {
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
    SharedPreferences.setMockInitialValues({});
    final s = Store(); await s.load();
    s.register(name:'Irfan', email:'irfan@xerafarm.id', password:'rahasia1', farmName:'Farm Village');
    tester.view.physicalSize = const Size(412,915); tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner:false,
      theme: ThemeData(fontFamily:'Roboto', colorScheme: ColorScheme.fromSeed(seedColor:kGreen), scaffoldBackgroundColor:kBg,
        appBarTheme: const AppBarTheme(backgroundColor:kGreen, foregroundColor:Colors.white),
        cardTheme: CardThemeData(color:Colors.white, elevation:0, shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)), margin:EdgeInsets.zero)),
      home: AnimatedBuilder(animation:s, builder:(_,_)=>DenahPage(store:s))));
    await tester.pump(const Duration(milliseconds:500));
    final before = kandangLatLng(s.of('kandang').first)!;
    expect(find.text('Buka kunci lokasi'), findsOneWidget);
    expect(find.text('Input koordinat'), findsOneWidget);
    expect(find.byIcon(Icons.location_on), findsWidgets);
    expect(find.byIcon(Icons.lock), findsNothing);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v135-denah.png'));
    // Ketuk peta saat terkunci: tidak berubah
    final mapRect = tester.getRect(find.byType(FlutterMap));
    await tester.tapAt(Offset(mapRect.right-70, mapRect.bottom-70));
    await tester.pump(const Duration(milliseconds:400));
    expect(kandangLatLng(s.of('kandang').first), before);
    expect(find.textContaining('terkunci'), findsWidgets);
    // Buka kunci lalu input koordinat
    await tester.tap(find.text('Buka kunci lokasi'));
    await tester.pump(const Duration(milliseconds:400));
    expect(kandangLocked(s.of('kandang').first), isFalse);
    await tester.tap(find.text('Input koordinat'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Input koordinat Kandang'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, '1.2000000');
    await tester.enterText(fields.last, '104.1000000');
    await tester.tap(find.text('Simpan koordinat'));
    await tester.pump(const Duration(milliseconds:500));
    expect(kandangLatLng(s.of('kandang').first), const LatLng(1.2,104.1));
    // Kunci lagi
    await tester.tap(find.text('Kunci lokasi'));
    await tester.pump(const Duration(milliseconds:400));
    expect(kandangLocked(s.of('kandang').first), isTrue);
  });
}
