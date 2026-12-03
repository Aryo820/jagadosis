import 'dart:async';

import 'package:aplikasi/models/history_model.dart';
import 'package:aplikasi/models/medicine_model.dart';
import 'package:aplikasi/models/user_profile_model.dart';
import 'package:aplikasi/repositories/history_repository.dart';
import 'package:aplikasi/repositories/medicine_repository.dart';
import 'package:aplikasi/repositories/user_profile_repository.dart';
import 'package:aplikasi/screens/profile/delete_account_page.dart';
import 'package:aplikasi/services/account_deletion_service.dart';
import 'package:aplikasi/services/auth_service.dart';
import 'package:aplikasi/services/notification_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Layanan tiruan halaman: mencatat panggilan tanpa menyentuh Firebase.
class _FakeDeletionService extends AccountDeletionService {
  _FakeDeletionService({this.passwordRequired = true, this.error, this.gate});

  final bool passwordRequired;
  final Object? error;
  final Completer<void>? gate;

  int calls = 0;
  String? lastPassword;

  @override
  bool get requiresPassword => passwordRequired;

  @override
  Future<void> deleteAccount({String? password}) async {
    calls++;
    lastPassword = password;
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
  }
}

/// Auth tiruan: hanya mencatat urutan langkah yang dipakai saat hapus akun.
class _FakeAuthService implements AuthService {
  _FakeAuthService(this.events);

  final List<String> events;
  bool signedIn = true;
  bool passwordProvider = true;
  bool googleVerified = true;
  Object? passwordError;
  Object? deleteError;

  @override
  bool get isSignedIn => signedIn;

  @override
  bool get hasPasswordProvider => passwordProvider;

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    events.add('reauth:password');
    if (passwordError != null) throw passwordError!;
  }

  @override
  Future<bool> reauthenticateWithGoogle() async {
    events.add('reauth:google');
    return googleVerified;
  }

  @override
  Future<void> deleteCurrentUser() async {
    events.add('auth:delete');
    if (deleteError != null) throw deleteError!;
  }

  @override
  User? get currentUser => throw UnimplementedError();

  @override
  bool get isEmailVerified => throw UnimplementedError();

  @override
  Future<User> register({
    required String name,
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<void> sendEmailVerification() => throw UnimplementedError();

  @override
  Future<void> reloadCurrentUser() => throw UnimplementedError();

  @override
  Future<User> login({required String email, required String password}) =>
      throw UnimplementedError();

  @override
  Future<({User user, bool isNewUser})?> signInWithGoogle() =>
      throw UnimplementedError();

  @override
  Future<void> sendPasswordResetEmail(String email) =>
      throw UnimplementedError();

  @override
  Future<void> signOut() => throw UnimplementedError();
}

class _FakeMedicineRepository implements MedicineRepository {
  _FakeMedicineRepository(this.events);

  final List<String> events;

  @override
  Future<void> deleteAllForUser() async => events.add('medicines');

  @override
  Future<void> addMedicine(MedicineModel medicine) =>
      throw UnimplementedError();

  @override
  Future<List<MedicineModel>> getAllMedicines() => throw UnimplementedError();

  @override
  Future<void> updateMedicine(MedicineModel medicine) =>
      throw UnimplementedError();

  @override
  Future<void> deleteMedicine(String id) => throw UnimplementedError();
}

class _FakeHistoryRepository implements HistoryRepository {
  _FakeHistoryRepository(this.events);

  final List<String> events;

  @override
  Future<void> deleteAllForUser() async => events.add('history');

  @override
  Future<void> addHistory(HistoryModel history) => throw UnimplementedError();

  @override
  Future<List<HistoryModel>> getAllHistories() => throw UnimplementedError();

  @override
  Future<List<HistoryModel>> getHistoriesByDate(DateTime date) =>
      throw UnimplementedError();

  @override
  Future<List<HistoryModel>> getHistoriesByMonth(int year, int month) =>
      throw UnimplementedError();

  @override
  Future<List<HistoryModel>> getHistoriesByYear(int year) =>
      throw UnimplementedError();

  @override
  Future<List<HistoryModel>> getHistoriesSince(DateTime start) =>
      throw UnimplementedError();
}

class _FakeProfileRepository implements UserProfileRepository {
  _FakeProfileRepository(this.events);

  final List<String> events;

  @override
  Future<void> deleteProfile() async => events.add('profile');

  @override
  Future<UserProfile?> fetch() => throw UnimplementedError();

  @override
  Future<void> save(UserProfile profile) => throw UnimplementedError();
}

class _FakeNotificationService implements NotificationService {
  _FakeNotificationService(this.events);

  final List<String> events;

  @override
  Future<void> cancelAll() async => events.add('notifications');

  @override
  Future<void> init() => throw UnimplementedError();

  @override
  Future<void> scheduleForMedicine(MedicineModel medicine) =>
      throw UnimplementedError();

  @override
  Future<void> notifyLowStockIfNeeded(MedicineModel medicine) =>
      throw UnimplementedError();

  @override
  Future<void> cancelLowStockNotification(String medicineId) =>
      throw UnimplementedError();

  @override
  Future<void> cancelForMedicine(String medicineId) =>
      throw UnimplementedError();

  @override
  Future<void> rescheduleAll() => throw UnimplementedError();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('requires-recent-login dipetakan ke pesan sesi kedaluwarsa', () {
    final message = AuthService.messageFromException(
      FirebaseAuthException(code: 'requires-recent-login'),
    );
    expect(message, contains('Sesi'));
  });

  group('AccountDeletionService', () {
    late List<String> events;
    late _FakeAuthService auth;
    late _FakeMedicineRepository medicines;
    late _FakeHistoryRepository histories;
    late _FakeProfileRepository profile;
    late _FakeNotificationService notifications;

    AccountDeletionService buildService() => AccountDeletionService(
      authService: auth,
      medicineRepository: medicines,
      historyRepository: histories,
      profileRepository: profile,
      notificationService: notifications,
    );

    setUp(() {
      events = [];
      auth = _FakeAuthService(events);
      medicines = _FakeMedicineRepository(events);
      histories = _FakeHistoryRepository(events);
      profile = _FakeProfileRepository(events);
      notifications = _FakeNotificationService(events);
    });

    test('akun email tanpa kata sandi ditolak sebelum data disentuh', () async {
      await expectLater(
        buildService().deleteAccount(),
        throwsA(isA<AccountDeletionException>()),
      );
      expect(events, isEmpty);
    });

    test('kata sandi salah menghentikan proses sebelum data dihapus', () async {
      auth.passwordError = FirebaseAuthException(code: 'wrong-password');

      await expectLater(
        buildService().deleteAccount(password: 'salah'),
        throwsA(isA<FirebaseAuthException>()),
      );
      expect(events, ['reauth:password']);
    });

    test('kata sandi benar menghapus data dengan urutan yang benar', () async {
      await buildService().deleteAccount(password: 'benar');

      expect(events, [
        'reauth:password',
        'medicines',
        'history',
        'profile',
        'auth:delete',
        'notifications',
      ]);
    });

    test('pemilih akun Google yang dibatalkan tidak menghapus data', () async {
      auth.passwordProvider = false;
      auth.googleVerified = false;

      await expectLater(
        buildService().deleteAccount(),
        throwsA(
          isA<AccountDeletionException>().having(
            (e) => e.message,
            'message',
            contains('Verifikasi Google dibatalkan'),
          ),
        ),
      );
      expect(events, ['reauth:google']);
    });

    test(
      'akun Google yang terverifikasi menghapus data dengan urutan benar',
      () async {
        auth.passwordProvider = false;

        await buildService().deleteAccount(password: 'diabaikan');

        expect(events, [
          'reauth:google',
          'medicines',
          'history',
          'profile',
          'auth:delete',
          'notifications',
        ]);
      },
    );

    test('tanpa sesi login tidak ada langkah yang dijalankan', () async {
      auth.signedIn = false;

      await expectLater(
        buildService().deleteAccount(password: 'benar'),
        throwsA(isA<AccountDeletionException>()),
      );
      expect(events, isEmpty);
    });

    test('requiresPassword mengikuti metode autentikasi akun', () {
      final service = buildService();
      expect(service.requiresPassword, isTrue);

      auth.passwordProvider = false;
      expect(service.requiresPassword, isFalse);
    });

    test(
      'gagal hapus akun setelah data terhapus memberi pesan jelas',
      () async {
        auth.deleteError = FirebaseAuthException(code: 'requires-recent-login');

        await expectLater(
          buildService().deleteAccount(password: 'benar'),
          throwsA(
            isA<AccountDeletionException>().having(
              (e) => e.message,
              'message',
              contains('Data akun sudah dihapus'),
            ),
          ),
        );
      },
    );
  });

  group('DeleteAccountPage', () {
    testWidgets('akun email: kolom password muncul dan tombol menunggu isian', (
      tester,
    ) async {
      final service = _FakeDeletionService();
      await tester.pumpWidget(
        MaterialApp(
          home: DeleteAccountPage(
            service: service,
            isGoogleAccountOverride: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('deleteAccountPassword')), findsOneWidget);

      final button = find.widgetWithText(ElevatedButton, 'Hapus Akun Permanen');
      await tester.ensureVisible(button);
      expect(tester.widget<ElevatedButton>(button).onPressed, isNull);

      final confirmationField = find.byKey(
        const Key('deleteAccountConfirmation'),
      );
      await tester.ensureVisible(confirmationField);
      await tester.enterText(confirmationField, 'HAPUS');
      await tester.pump();
      expect(tester.widget<ElevatedButton>(button).onPressed, isNull);

      final passwordField = find.byKey(const Key('deleteAccountPassword'));
      await tester.ensureVisible(passwordField);
      await tester.enterText(passwordField, 'rahasia123');
      await tester.pump();
      expect(tester.widget<ElevatedButton>(button).onPressed, isNotNull);

      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(service.calls, 1);
      expect(service.lastPassword, 'rahasia123');
      expect(find.text('Akun berhasil dihapus'), findsOneWidget);
    });

    testWidgets('akun email: kata sandi bisa ditampilkan dan disembunyikan', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DeleteAccountPage(
            service: _FakeDeletionService(),
            isGoogleAccountOverride: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final passwordField = find.byKey(const Key('deleteAccountPassword'));
      await tester.ensureVisible(passwordField);
      expect(tester.widget<TextField>(passwordField).obscureText, isTrue);

      await tester.tap(
        find.byKey(const Key('deleteAccountPasswordVisibility')),
      );
      await tester.pump();
      expect(tester.widget<TextField>(passwordField).obscureText, isFalse);

      await tester.tap(
        find.byKey(const Key('deleteAccountPasswordVisibility')),
      );
      await tester.pump();
      expect(tester.widget<TextField>(passwordField).obscureText, isTrue);
    });

    testWidgets('akun Google: tanpa kolom password dan dikirim null', (
      tester,
    ) async {
      final service = _FakeDeletionService(passwordRequired: false);
      await tester.pumpWidget(
        MaterialApp(
          home: DeleteAccountPage(
            service: service,
            isGoogleAccountOverride: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('deleteAccountPassword')), findsNothing);
      expect(find.textContaining('memilih akun Google'), findsOneWidget);

      final confirmationField = find.byKey(
        const Key('deleteAccountConfirmation'),
      );
      await tester.ensureVisible(confirmationField);
      await tester.enterText(confirmationField, 'hapus');
      await tester.pump();

      final button = find.widgetWithText(ElevatedButton, 'Hapus Akun Permanen');
      await tester.ensureVisible(button);
      expect(tester.widget<ElevatedButton>(button).onPressed, isNotNull);

      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(service.calls, 1);
      expect(service.lastPassword, isNull);
    });

    testWidgets('deteksi jenis akun memakai service saat tanpa override', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DeleteAccountPage(
            service: _FakeDeletionService(passwordRequired: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('deleteAccountPassword')), findsOneWidget);
    });

    testWidgets(
      'password salah: pesan error tampil dan kata sandi dikosongkan',
      (tester) async {
        final service = _FakeDeletionService(
          error: FirebaseAuthException(code: 'wrong-password'),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: DeleteAccountPage(
              service: service,
              isGoogleAccountOverride: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final confirmationField = find.byKey(
          const Key('deleteAccountConfirmation'),
        );
        await tester.ensureVisible(confirmationField);
        await tester.enterText(confirmationField, 'HAPUS');

        final passwordField = find.byKey(const Key('deleteAccountPassword'));
        await tester.ensureVisible(passwordField);
        await tester.enterText(passwordField, 'salah');
        await tester.pump();

        final button = find.widgetWithText(
          ElevatedButton,
          'Hapus Akun Permanen',
        );
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(find.text('Email atau kata sandi salah.'), findsOneWidget);
        expect(find.text('Akun berhasil dihapus'), findsNothing);
        expect(
          tester.widget<TextField>(passwordField).controller?.text,
          isEmpty,
        );
      },
    );

    testWidgets('verifikasi Google dibatalkan: error tampil, data aman', (
      tester,
    ) async {
      final service = _FakeDeletionService(
        passwordRequired: false,
        error: const AccountDeletionException(
          'Verifikasi Google dibatalkan. Akun tidak dihapus.',
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: DeleteAccountPage(
            service: service,
            isGoogleAccountOverride: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final confirmationField = find.byKey(
        const Key('deleteAccountConfirmation'),
      );
      await tester.ensureVisible(confirmationField);
      await tester.enterText(confirmationField, 'HAPUS');
      await tester.pump();

      final button = find.widgetWithText(ElevatedButton, 'Hapus Akun Permanen');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(
        find.text('Verifikasi Google dibatalkan. Akun tidak dihapus.'),
        findsOneWidget,
      );
      expect(find.text('Akun berhasil dihapus'), findsNothing);
      expect(service.calls, 1);
    });

    testWidgets('tombol tidak bisa ditekan berkali-kali selama proses', (
      tester,
    ) async {
      final gate = Completer<void>();
      final service = _FakeDeletionService(gate: gate);
      await tester.pumpWidget(
        MaterialApp(
          home: DeleteAccountPage(
            service: service,
            isGoogleAccountOverride: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final confirmationField = find.byKey(
        const Key('deleteAccountConfirmation'),
      );
      await tester.ensureVisible(confirmationField);
      await tester.enterText(confirmationField, 'HAPUS');

      final passwordField = find.byKey(const Key('deleteAccountPassword'));
      await tester.ensureVisible(passwordField);
      await tester.enterText(passwordField, 'rahasia123');
      await tester.pump();

      final button = find.byType(ElevatedButton);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      expect(service.calls, 1);

      await tester.tap(button, warnIfMissed: false);
      await tester.pump();
      expect(service.calls, 1);

      gate.complete();
      await tester.pumpAndSettle();
      expect(service.calls, 1);
      expect(find.text('Akun berhasil dihapus'), findsOneWidget);
    });
  });
}
