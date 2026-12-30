import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

Future<Store> freshOwner() async {
  SharedPreferences.setMockInitialValues({});
  final s = Store();
  await s.load();
  final err = s.register(
    name: 'Irfan',
    email: 'irfan@xerafarm.id',
    password: 'rahasia123',
    farmName: 'Peternakan Berkah',
  );
  expect(err, isNull);
  return s;
}

Future<void> pumpDenah(WidgetTester tester, Store s) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: AnimatedBuilder(
        animation: s,
        builder: (_, _) => DenahPage(store: s),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // flutter_map menyimpan cache ubin lewat path_provider; di tes arahkan
  // ke folder sementara.
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => Directory.systemTemp.path,
      );

  test('versi 1.3.1+15', () {
    expect(kAppVersion, '1.3.1+15');
  });

  test('kandangLatLng membaca lat/lng valid saja', () {
    expect(
      kandangLatLng({'lat': 1.13, 'lng': 104.05}),
      const LatLng(1.13, 104.05),
    );
    expect(kandangLatLng({'lat': '1.13', 'lng': 104.05}), isNull);
    expect(kandangLatLng({'lat': 999, 'lng': 104.05}), isNull);
    expect(kandangLatLng({}), isNull);
    expect(coordText(const LatLng(1.13, 104.05)), '1.130000, 104.050000');
    expect(kBatamCenter, const LatLng(1.13, 104.05));
  });

  testWidgets('denah OSM tampil: penanda, atribusi, daftar, koordinat', (
    tester,
  ) async {
    final s = await freshOwner();
    await pumpDenah(tester, s);
    expect(find.text('Denah kandang'), findsOneWidget);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('Peta'), findsOneWidget);
    expect(find.text('Satelit'), findsOneWidget);
    expect(find.text('Lokasi saya'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap contributors'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Daftar kandang'), 120);
    expect(find.text('Daftar kandang'), findsOneWidget);
    expect(find.textContaining('Koordinat:'), findsOneWidget);
    // Seed kandang punya koordinat contoh di Batam.
    for (final e in s.of('kandang')) {
      expect(kandangLatLng(e), isNotNull, reason: '${e['nama']}');
    }
    // Toggle satelit mengganti atribusi ke Esri.
    await tester.tap(find.text('Satelit'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Esri, Maxar'), findsWidgets);
    await tester.tap(find.text('Peta'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('OpenStreetMap contributors'), findsWidgets);
  });

  testWidgets('ketuk daftar memilih kandang, ketuk peta memindah penanda '
      'dan tersimpan persisten', (tester) async {
    final s = await freshOwner();
    await pumpDenah(tester, s);
    // Pilih Kandang B dari daftar bawah.
    await tester.tap(find.text('Kandang B').last);
    await tester.pump(const Duration(milliseconds: 300));
    final before = kandangLatLng(
      s.of('kandang').firstWhere((e) => e['nama'] == 'Kandang B'),
    )!;
    expect(find.textContaining(coordText(before)), findsWidgets);
    // Ketuk peta di titik kosong kanan bawah area peta.
    final mapRect = tester.getRect(find.byType(FlutterMap));
    await tester.tapAt(Offset(mapRect.right - 70, mapRect.bottom - 70));
    await tester.pump(const Duration(milliseconds: 400));
    final after = kandangLatLng(
      s.of('kandang').firstWhere((e) => e['nama'] == 'Kandang B'),
    )!;
    expect(after, isNot(before));
    // Persisten: muat ulang dari SharedPreferences.
    await tester.pump(const Duration(milliseconds: 200));
    final s2 = Store();
    await s2.load();
    final reloaded = kandangLatLng(
      s2.of('kandang').firstWhere((e) => e['nama'] == 'Kandang B'),
    );
    expect(reloaded, after);
  });

  testWidgets('kasir tidak bisa membuka denah (batasan peran)', (tester) async {
    final s = await freshOwner();
    final (inv, _) = s.createInvite('kasir@xerafarm.id', 'kasir');
    s.logout();
    s.register(
      name: 'Kasir Satu',
      email: 'kasir@xerafarm.id',
      password: 'rahasia123',
      farmName: '',
      inviteCode: '${inv!['code']}',
    );
    expect(s.can('denah'), isFalse);
    await pumpDenah(tester, s);
    expect(find.byType(FlutterMap), findsNothing);
    expect(
      find.textContaining('tidak tersedia untuk peran Kasir'),
      findsOneWidget,
    );
  });

  testWidgets('seret penanda memindah dan menyimpan koordinat', (tester) async {
    final s = await freshOwner();
    await pumpDenah(tester, s);
    final before = kandangLatLng(s.of('kandang').first)!;
    // Label penanda pertama di peta (sebelum kartu info & daftar).
    await tester.drag(find.text('Kandang A').first, const Offset(50, 40));
    await tester.pump(const Duration(milliseconds: 400));
    final after = kandangLatLng(s.of('kandang').first)!;
    expect(after, isNot(before));
  });
}
