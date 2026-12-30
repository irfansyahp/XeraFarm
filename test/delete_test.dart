import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';
void main() {
  testWidgets('Tombol hapus kandang terlihat, konfirmasi, hilang persist', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 915); tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const XeraFarmApp()); await tester.pumpAndSettle();
    await tester.tap(find.text('Daftar')); await tester.pumpAndSettle();
    final f = find.byType(TextFormField);
    await tester.enterText(f.at(0), 'Irfan'); await tester.enterText(f.at(1), 'i@example.com');
    await tester.enterText(f.at(2), 'Farm Uji'); await tester.enterText(f.at(3), 'rahasia1'); await tester.enterText(f.at(4), 'rahasia1');
    await tester.ensureVisible(find.text('Daftar dan mulai')); await tester.tap(find.text('Daftar dan mulai')); await tester.pumpAndSettle();
    await tester.tap(find.text('Kandang').first); await tester.pumpAndSettle();
    expect(find.text('Kandang A'), findsOneWidget);
    expect(find.byTooltip('Hapus'), findsWidgets);
    await tester.tap(find.byTooltip('Hapus').first); await tester.pumpAndSettle();
    expect(find.text('Hapus data?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus')); await tester.pumpAndSettle();
    expect(find.text('Kandang A'), findsNothing);
    // restart app: sesi persist, data tetap hilang
    await tester.pumpWidget(const SizedBox()); await tester.pumpWidget(const XeraFarmApp()); await tester.pumpAndSettle();
    await tester.tap(find.text('Kandang').first); await tester.pumpAndSettle();
    expect(find.text('Kandang A'), findsNothing);
  });
}
