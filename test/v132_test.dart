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
  testWidgets('v1.3.2 akun WhatsApp dan undangan email WA', (tester) async {
    await tester.runAsync(() async {
      final roboto = FontLoader('Roboto');
      for (final f in ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold']) {
        roboto.addFont(Future.value(ByteData.sublistView(
            await File('assets/fonts/$f.ttf').readAsBytes())));
      }
      await roboto.load();
      final home = Platform.environment['HOME']!;
      final icons = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(await File(
                '$home/workspace/tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
            .readAsBytes())));
      await icons.load();
    });
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = Store();
    await s.load();
    s.register(name: 'Irfan', email: 'irfan@xerafarm.id', password: 'rahasia123', farmName: 'Farm Village');
    final theme = ThemeData(
      fontFamily: 'Roboto',
      colorScheme: ColorScheme.fromSeed(seedColor: kGreen),
      scaffoldBackgroundColor: kBg,
      appBarTheme: const AppBarTheme(backgroundColor: kGreen, foregroundColor: Colors.white),
      cardTheme: CardThemeData(color: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), margin: EdgeInsets.zero),
    );
    await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: theme,
        home: AnimatedBuilder(animation: s, builder: (_, _) => AkunPage(store: s))));
    await tester.pump(const Duration(milliseconds: 400));
    for (final t in ['Profil', 'Keamanan', 'Profil saya']) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v132-akun.png'));
    await tester.scrollUntilVisible(find.text('Bisnis'), 300);
    expect(find.text('Anggota & undangan'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bantuan'), 300);
    expect(find.text('Layanan Pelanggan'), findsOneWidget);
    await tester.ensureVisible(find.text('Anggota & undangan')); await tester.pumpAndSettle();
    await tester.tap(find.text('Anggota & undangan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undang karyawan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'karyawan@email.com');
    await tester.enterText(find.byType(TextField).at(1), '081234567890');
    await tester.tap(find.text('Buat kode undangan'));
    await tester.pumpAndSettle();
    expect(find.text('Kirim Email'), findsOneWidget);
    expect(find.text('Kirim WhatsApp'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v132-undangan.png'));
  });
}
