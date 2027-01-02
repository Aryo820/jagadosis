import 'dart:io';
import 'dart:ui' as ui;

import 'package:aplikasi/database/preference_handler.dart';
import 'package:aplikasi/models/history_model.dart';
import 'package:aplikasi/models/medicine_model.dart';
import 'package:aplikasi/repositories/history_repository.dart';
import 'package:aplikasi/repositories/medicine_repository.dart';
import 'package:aplikasi/screens/auth/login_page.dart';
import 'package:aplikasi/screens/auth/register_page.dart';
import 'package:aplikasi/screens/dashboard_page.dart';
import 'package:aplikasi/screens/meds/medicine_form_page.dart';
import 'package:aplikasi/screens/profile/data_diri_page.dart';
import 'package:aplikasi/screens/profile/emergency_contacts_page.dart';
import 'package:aplikasi/screens/profile/help_center_page.dart';
import 'package:aplikasi/screens/profile/notification_settings_page.dart';
import 'package:aplikasi/utils/app_colors.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

// rtk proxy flutter test --dart-define=REVIEW=putaran5 test/visual_review_test.dart
// PNG memakai build/{Inter,PlusJakartaSans}.ttf; tes biasa bisa memakai Roboto SDK.
const version = String.fromEnvironment('REVIEW');
const frame = Key('review');
const email = 'alamat.panjang.pengguna.contoh@example.invalid';
final today = DateTime(2027, 1, 1, 7);
final medicine = MedicineModel(
  id: 'sample',
  medicineName: 'Vitamin B Kompleks Pelepasan Bertahap',
  dose: '1 Tablet • Sesudah Makan • 2x Sehari',
  scheduleTime: '08:00, 20:00',
  status: 'pending, pending',
  statusDate: '2027-01-01',
  createdAt: today,
  stock: 16,
  stockPerDose: 1,
  refillThreshold: 3,
);

class Medicines extends Fake implements MedicineRepository {
  Medicines(this.populated);
  final bool populated;
  @override
  Future<List<MedicineModel>> getAllMedicines() async =>
      populated ? [medicine] : [];
}

class Logs extends Fake implements HistoryRepository {
  Logs(this.populated, {this.status = 'missed'});
  final bool populated;
  final String status;
  @override
  Future<List<HistoryModel>> getHistoriesByDate(DateTime date) async =>
      populated
      ? [
          HistoryModel(
            id: 'log',
            medicineName: 'Vitamin C',
            takenAt: today,
            status: status,
          ),
        ]
      : [];
  @override
  Future<List<HistoryModel>> getHistoriesSince(DateTime start) =>
      getHistoriesByDate(today);
  @override
  Future<List<HistoryModel>> getHistoriesByMonth(int year, int month) =>
      getHistoriesByDate(today);
  @override
  Future<List<HistoryModel>> getHistoriesByYear(int year) =>
      getHistoriesByDate(today);
}

class FailedMedicines extends Fake implements MedicineRepository {
  @override
  Future<List<MedicineModel>> getAllMedicines() async =>
      throw StateError('offline');
}

class CompleteLogs extends Logs {
  CompleteLogs() : super(true, status: 'taken');
  @override
  Future<List<HistoryModel>> getHistoriesSince(DateTime start) async => [
    for (var i = 0; i < 60; i++)
      HistoryModel(
        id: 'day$i',
        medicineName: 'Vitamin C',
        takenAt: today.subtract(Duration(days: i)),
        status: 'taken',
      ),
  ];
}

class MixedLogs extends Logs {
  MixedLogs() : super(true);

  @override
  Future<List<HistoryModel>> getHistoriesByMonth(int year, int month) async => [
    for (final (i, status) in ['taken', 'missed', 'missed'].indexed)
      HistoryModel(
        id: 'log$i',
        medicineName: 'Vitamin C',
        takenAt: today.add(Duration(hours: i)),
        status: status,
      ),
  ];
}

void checkMilestones(WidgetTester t, int reached) {
  const days = [1, 7, 14, 30, 60];
  for (final (i, day) in days.indexed) {
    final marker = t.widget<Icon>(find.byKey(ValueKey('milestone-$day')));
    expect(
      marker.icon,
      i < reached ? Icons.check_circle_rounded : Icons.circle_outlined,
    );
    if (i == reached) expect(marker.color, AppColors.medicalBlue);
  }
}

Future<void> checkLayout(WidgetTester t) async {
  expect(t.takeException(), isNull);
  for (final text in t.widgetList<Text>(find.byType(Text))) {
    expect(
      text.style?.fontSize ?? 14,
      greaterThanOrEqualTo(13),
      reason: text.data,
    );
  }
  await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
}

Future<void> capturePage(WidgetTester tester, String name) async {
  if (version.isEmpty) return;
  final size = tester.view.physicalSize;
  for (var i = 0; i < 5; i++) {
    var extra = 0.0;
    for (final state in tester.stateList<ScrollableState>(
      find.byType(Scrollable),
    )) {
      if (state.position.axis == Axis.vertical &&
          state.position.maxScrollExtent > extra) {
        extra = state.position.maxScrollExtent;
      }
    }
    if (extra < 1) break;
    tester.view.physicalSize += Offset(0, extra.ceilToDouble());
    await tester.pumpAndSettle();
  }
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(frame),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    expect(image.width, 780);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final dir = Directory('build/review/$version')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  tester.view.physicalSize = size;
  await tester.pumpAndSettle();
}

Future<void> showPage(
  WidgetTester t,
  Widget page,
  double width, {
  bool contact = false,
}) async {
  SharedPreferences.setMockInitialValues({
    'userName': 'Rani Contoh',
    'userEmail': email,
    if (contact)
      'emergencyContacts':
          '[{"id":"1","name":"Keluarga Contoh dengan Nama yang Sangat Panjang","relation":"Keluarga","phone":"0000000000"}]',
  });
  await PreferenceHandler.init();
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, 844);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    RepaintBoundary(
      key: frame,
      child: MaterialApp(
        key: UniqueKey(),
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.medicalBlue,
            primary: AppColors.medicalBlue,
          ),
        ),
        home: page,
      ),
    ),
  );
  await t.pumpAndSettle();
}

DashboardPage dashboard(bool filled) => DashboardPage(
  medicines: Medicines(filled),
  history: Logs(filled),
  now: () => today,
);

void checkContrast(Color foreground, Color background) {
  final ink = Color.alphaBlend(foreground, background);
  expect(
    (background.computeLuminance() + .05) / (ink.computeLuminance() + .05),
    greaterThanOrEqualTo(4.5),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('id_ID');
    final sdk = Platform.environment['FLUTTER_ROOT'];
    if (version.isNotEmpty) {
      expect(version, matches(RegExp(r'^[a-zA-Z0-9_-]+$')));
    }
    if (version.isNotEmpty || sdk != null) {
      for (final family in [
        'Inter',
        'PlusJakartaSans',
        'Roboto',
        'MaterialIcons',
      ]) {
        final path = switch (family) {
          'MaterialIcons' =>
            'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
          _
              when family != 'Roboto' &&
                  (version.isNotEmpty ||
                      File('build/$family.ttf').existsSync()) =>
            'build/$family.ttf',
          _ => '$sdk/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
        };
        final data = File(path).readAsBytesSync().buffer.asByteData();
        for (final alias in {
          family,
          if (family != 'MaterialIcons' && family != 'Roboto')
            for (final w in FontWeight.values)
              (family == 'Inter'
                      ? GoogleFonts.inter(fontWeight: w)
                      : GoogleFonts.plusJakartaSans(fontWeight: w))
                  .fontFamily!,
        }) {
          await (FontLoader(alias)..addFont(Future.value(data))).load();
        }
      }
    }
  });
  testWidgets('Status harian menghitung dosis terlewat, bukan semua catatan', (
    t,
  ) async {
    await showPage(
      t,
      DashboardPage(
        medicines: Medicines(false),
        history: MixedLogs(),
        now: () => today,
      ),
      320,
    );
    await t.tap(find.text('Riwayat'));
    await t.pumpAndSettle();
    await t.tap(find.text('Bulanan'));
    await t.pumpAndSettle();
    expect(find.text('2 dosis terlewat'), findsOneWidget);
    expect(find.text('1/3 diminum'), findsOneWidget);
    expect(
      t.widget<Text>(find.text('Vitamin C').first).style!.fontSize,
      greaterThanOrEqualTo(15),
    );
    expect(
      t.widget<Text>(find.text('07:00')).style!.fontSize,
      greaterThanOrEqualTo(15),
    );
    await checkLayout(t);
  });
  testWidgets('Target satu hari tercapai, tujuh hari berikutnya', (t) async {
    await showPage(
      t,
      DashboardPage(
        medicines: Medicines(false),
        history: Logs(true, status: 'taken'),
        now: () => today,
      ),
      320,
    );
    await t.tap(find.text('Riwayat'));
    await t.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    await t.ensureVisible(find.text('1 hari').first);
    await t.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Langkah Awal, 1 hari. Tercapai'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Minggu Semangat, 7 hari. Target berikutnya'),
      findsOneWidget,
    );
    expect(find.text('Minggu Semangat · 7 hari'), findsOneWidget);
    checkMilestones(t, 1);
    await checkLayout(t);
  });
  testWidgets('Semua target selesai hanya setelah 60 hari', (t) async {
    await showPage(
      t,
      DashboardPage(
        medicines: Medicines(false),
        history: CompleteLogs(),
        now: () => today,
      ),
      320,
    );
    await t.tap(find.text('Riwayat'));
    await t.pumpAndSettle();
    checkMilestones(t, 5);
    expect(find.text('Semua lencana terbuka'), findsOneWidget);
    expect(find.text('Target berikutnya'), findsNothing);
    await checkLayout(t);
  });
  for (final (date, range) in [
    (DateTime(2027, 3, 30), '29 Mar – 4 Apr 2027'),
    (DateTime(2027, 1, 5), '4–10 Jan 2027'),
  ]) {
    testWidgets('Rentang $range', (t) async {
      await showPage(
        t,
        DashboardPage(
          medicines: Medicines(false),
          history: Logs(false),
          now: () => date,
        ),
        320,
      );
      await t.tap(find.text('Riwayat'));
      await t.pumpAndSettle();
      expect(find.text(range), findsOneWidget);
      await checkLayout(t);
    });
  }
  for (final width
      in version.isEmpty ? [320.0, 360.0, 390.0, 430.0] : [390.0]) {
    testWidgets('Gagal memuat $width', (t) async {
      await showPage(
        t,
        DashboardPage(medicines: FailedMedicines(), history: Logs(false)),
        width,
      );
      expect(find.text('Coba lagi'), findsOneWidget);
      expect(find.text('Belum ada jadwal obat'), findsNothing);
      await t.tap(find.text('Obat').last);
      await t.pumpAndSettle();
      expect(find.text('Coba lagi'), findsOneWidget);
      expect(find.text('0 obat'), findsNothing);
    });
    for (final filled in [false, true]) {
      testWidgets('Dashboard $width $filled', (t) async {
        await showPage(t, dashboard(filled), width);
        for (final label in ['Beranda', 'Riwayat', 'Obat', 'Profil']) {
          if (label != 'Beranda') {
            await t.tap(find.text(label).last);
            await t.pumpAndSettle();
          }
          if (label == 'Profil' && filled) break;
          await capturePage(t, '$label-${filled ? 'isi' : 'kosong'}');
          await checkLayout(t);
          if (label == 'Beranda') {
            final tabs = ['Beranda', 'Riwayat', 'Obat', 'Profil'].map(
              (s) => t
                  .getSize(
                    find
                        .ancestor(
                          of: find.text(s).last,
                          matching: find.byType(InkWell),
                        )
                        .first,
                  )
                  .width,
            );
            expect(tabs.toSet(), hasLength(1));
            expect(find.textContaining('Meds'), findsNothing);
            if (!filled) {
              expect(find.textContaining('tab Obat'), findsOneWidget);
              expect(find.text('Kepatuhan hari ini'), findsNothing);
            }
            if (filled) {
              expect(
                t.widget<Text>(find.text('Sisa stok: 16')).style!.fontSize,
                greaterThanOrEqualTo(15),
              );
              expect(find.text('0 dari 2 dosis diminum'), findsOneWidget);
              expect(find.text('Tandai sudah diminum'), findsOneWidget);
            }
            expect(
              t.getTopLeft(find.text('Jadwal hari ini')).dy,
              lessThan(t.getTopLeft(find.text('Pencapaian')).dy),
            );
          }
          if (label == 'Riwayat') {
            checkMilestones(t, 0);
            expect(find.text('28 Des 2026 – 3 Jan 2027'), findsOneWidget);
            if (filled) {
              expect(find.text('Terlewat'), findsOneWidget);
              expect(find.textContaining('Obat terlewat'), findsNothing);
              final morning = t.widget<Text>(find.text('Pagi')).style!.color!;
              checkContrast(
                morning,
                Color.alphaBlend(morning.withAlpha(25), Colors.white),
              );
            }
            expect(
              t.getTopLeft(find.text('Hari ini')).dy,
              lessThan(t.getTopLeft(find.text('Pencapaian')).dy),
            );
          }
          if (label == 'Beranda' || label == 'Riwayat') {
            expect(find.text('0%'), filled ? findsOneWidget : findsNothing);
          }
          if (label == 'Riwayat') {
            expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
            expect(find.textContaining('Langkah Awal'), findsOneWidget);
            expect(
              t.getSize(find.byKey(const ValueKey('first-target'))).height,
              lessThan(180),
            );
            if (!filled) {
              expect(find.text('Kepatuhan'), findsNothing);
              expect(find.textContaining('Belum ada catatan'), findsOneWidget);
            }
            for (final mode in ['Bulanan', 'Tahunan']) {
              await t.tap(find.text(mode));
              await t.pumpAndSettle();
              await checkLayout(t);
              expect(find.text('Coba lagi'), findsNothing);
              final future = t.widget<Text>(
                find.text(mode == 'Bulanan' ? '21' : 'Feb').first,
              );
              checkContrast(future.style!.color!, const Color(0xFFF4F7FC));
              if (mode == 'Bulanan') {
                expect(future.style!.fontSize, greaterThanOrEqualTo(15));
              }
              if (filled && mode == 'Tahunan') {
                expect(
                  t.getCenter(find.text('Jan')).dy,
                  closeTo(t.getCenter(find.text('Feb')).dy, 1),
                );
                expect(
                  find.descendant(
                    of: find.byType(GridView),
                    matching: find.text('1 catatan'),
                  ),
                  findsOneWidget,
                );
              }
              if (filled) {
                final status = t
                    .widget<Text>(find.text('1 dosis terlewat'))
                    .style!
                    .color!;
                checkContrast(
                  status,
                  Color.alphaBlend(const Color(0x14EB5757), Colors.white),
                );
              }
              if (filled) await capturePage(t, mode);
            }
          }
          if (label == 'Profil') {
            final delete = t.element(find.text('Hapus akun'));
            checkContrast(
              DefaultTextStyle.of(delete).style.color!,
              const Color(0xFFF4F7FC),
            );
            await t.ensureVisible(find.text('Kontak darurat'));
            await t.tap(find.text('Kontak darurat'));
            await t.pumpAndSettle();
            expect(find.byType(EmergencyContactsPage), findsOneWidget);
          }
          expect(t.takeException(), isNull);
        }
      });
    }
    for (final entry in <String, Widget>{
      'Masuk': LoginPage(),
      'Daftar': RegisterPage(),
      'Tambah': const MedicineFormPage(),
      'Edit': MedicineFormPage(medicine: medicine),
      'Data': const DataDiriPage(),
      'Notifikasi': const NotificationSettingsPage(),
      'Kontak': const EmergencyContactsPage(),
      'Kontak-isi': const EmergencyContactsPage(),
      'Bantuan': const HelpCenterPage(),
    }.entries) {
      testWidgets('${entry.key} $width', (t) async {
        await showPage(
          t,
          entry.value,
          width,
          contact: entry.key == 'Kontak-isi',
        );
        await capturePage(t, entry.key);
        await checkLayout(t);
        if (['Masuk', 'Daftar', 'Data', 'Edit', 'Tambah'].contains(entry.key)) {
          final fields = t.widgetList<TextField>(find.byType(TextField));
          expect(fields, isNotEmpty);
          for (final field in fields) {
            final line = field.decoration!.enabledBorder!.borderSide.color;
            expect(
              1.05 / (line.computeLuminance() + .05),
              greaterThanOrEqualTo(3),
            );
          }
        }
        if (entry.key == 'Data') {
          final hint = t.getTopLeft(
            find.text('Tulis alergi atau kondisi medis'),
          );
          expect(
            t.getTopLeft(find.byIcon(Icons.warning_amber_rounded)).dy,
            closeTo(hint.dy, 5),
          );
          expect(find.text('Riwayat alergi / kondisi medis'), findsOneWidget);
          final address = find.byKey(const Key('profile-email'));
          final text = t.widget<Text>(address);
          expect(text.data!.replaceAll('\u200b', ''), email);
          expect(text.semanticsLabel, email);
          expect(PreferenceHandler.userEmail, email);
          expect(
            find.ancestor(of: address, matching: find.byType(EditableText)),
            findsNothing,
          );
          expect(find.text('Pilih tanggal'), findsOneWidget);
        }
        if (entry.key == 'Edit' || entry.key == 'Tambah') {
          final dose = t.getRect(find.byType(TextFormField).at(1));
          final unit = t.getRect(find.byKey(const ValueKey('unit-field')));
          expect(dose.top, closeTo(unit.top, .1));
          expect(dose.bottom, closeTo(unit.bottom, .1));
          expect(find.text('08:00'), findsOneWidget);
          expect(t.getBottomRight(find.text('08:00')).dy, lessThan(844));
          if (entry.key == 'Edit') expect(find.text('20:00'), findsOneWidget);
          final chevrons = find.byIcon(Icons.keyboard_arrow_down_rounded);
          expect(
            t.getCenter(chevrons.first).dx,
            closeTo(t.getCenter(chevrons.at(1)).dx, 1),
          );
          expect(find.text('Kapan obat diminum?'), findsOneWidget);
          final first = t.getRect(find.text('Sebelum makan'));
          final second = t.getRect(find.text('Sesudah makan'));
          expect(first.center.dy, closeTo(second.center.dy, 1));
          expect(
            t.getCenter(find.text('Atur jeda')).dy,
            closeTo(t.getCenter(find.text('Setiap hari')).dy, 1),
          );
        }
        if (entry.key == 'Kontak-isi') {
          expect(
            t.getCenter(find.text('0000000000')).dy,
            closeTo(t.getCenter(find.byTooltip('Hubungi')).dy, 1),
          );
        }
        if (entry.key == 'Daftar') {
          t.view.physicalSize = Size(width, width <= 360 ? 640 : 760);
          await t.pumpAndSettle();
          final page = t.state<ScrollableState>(find.byType(Scrollable).first);
          expect(page.position.maxScrollExtent, 0);
          expect(find.text('Masuk').hitTestable(), findsOneWidget);
          for (final label in ['Syarat & Ketentuan', 'Kebijakan Privasi']) {
            expect(
              t.widget<Text>(find.text(label)).style!.fontSize,
              greaterThanOrEqualTo(14),
            );
            expect(find.textContaining(label), findsOneWidget);
            expect(
              t
                  .getSize(
                    find.ancestor(
                      of: find.text(label),
                      matching: find.byType(TextButton),
                    ),
                  )
                  .height,
              greaterThanOrEqualTo(44),
            );
          }
          final submit = find.ancestor(
            of: find.text('Daftar'),
            matching: find.byType(ElevatedButton),
          );
          expect(find.textContaining('Dengan mendaftar'), findsOneWidget);
          expect(t.widget<ElevatedButton>(submit).onPressed, isNotNull);
          final password = find.byType(TextFormField).last;
          await t.tap(password);
          t.view.viewInsets = const FakeViewPadding(bottom: 320);
          await t.pumpAndSettle();
          expect(password.hitTestable(), findsOneWidget);
          await t.ensureVisible(submit);
          await t.pumpAndSettle();
          expect(submit.hitTestable(), findsOneWidget);
        }
        if (entry.key == 'Bantuan') {
          await t.tap(find.byType(ExpansionTile).first);
          await t.pumpAndSettle();
          expect(find.textContaining('Buka tab'), findsOneWidget);
          expect(
            t.getTopLeft(find.textContaining('Buka tab')).dx,
            closeTo(t.getTopLeft(find.text('Cara menambah obat')).dx, 1),
          );
          expect(
            t.getTopLeft(find.text('1.')).dx,
            lessThan(t.getTopLeft(find.textContaining('Buka tab')).dx),
          );
          expect(find.textContaining('v1.0.0'), findsNothing);
          await capturePage(t, 'Bantuan-terbuka');
        }
        if (entry.key == 'Masuk') {
          expect(find.text('••••••••'), findsNothing);
          expect(find.text('Masukkan kata sandi'), findsOneWidget);
        }
        if (entry.key == 'Notifikasi') {
          final menu = find.byType(DropdownButton<int>);
          await t.ensureVisible(menu);
          await t.tap(menu);
          await t.pumpAndSettle();
          expect(find.textContaining('menit').hitTestable(), findsWidgets);
          final item = find.textContaining('menit').hitTestable().last;
          final value = t.widget<Text>(item).data!;
          await t.tap(item);
          await t.pumpAndSettle();
          expect(value, '${PreferenceHandler.notificationSnooze} menit');
        }
        expect(t.takeException(), isNull);
      });
    }
  }
}
