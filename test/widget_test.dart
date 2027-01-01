// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:aplikasi/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Splash screen smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Judul 'JagaDosis' pada splash sedang dinonaktifkan (dikomentari di
    // splash_screen.dart); yang selalu tampil adalah tagline-nya.
    expect(find.text('Pendamping Pintar Jadwal Obat Anda'), findsOneWidget);

    // Lepas (unmount) splash sebelum timer navigasinya menyala: dispose
    // membatalkan timer tersebut, sehingga test tidak lanjut ke AuthGate yang
    // membutuhkan Firebase (tidak tersedia di lingkungan test).
    await tester.pumpWidget(const SizedBox());
  });
}
