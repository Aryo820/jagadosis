import 'package:aplikasi/screens/profile/delete_account_page.dart';
import 'package:aplikasi/services/account_deletion_service.dart';
import 'package:aplikasi/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Layanan tiruan: mencatat panggilan tanpa menyentuh Firebase/Firestore.
class _FakeDeletionService extends AccountDeletionService {
  int calls = 0;

  @override
  Future<void> deleteAccount() async {
    calls++;
  }
}

/// Layanan tiruan yang selalu gagal untuk menguji pesan error di UI.
class _FailingDeletionService extends AccountDeletionService {
  @override
  Future<void> deleteAccount() async {
    throw const AccountDeletionException(
      'Sesi login sudah terlalu lama. Silakan masuk ulang.',
    );
  }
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

  group('DeleteAccountPage', () {
    testWidgets(
      'akun email: tanpa kolom password, tombol aktif setelah "HAPUS" diketik',
      (tester) async {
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

        expect(find.byKey(const Key('deleteAccountPassword')), findsNothing);

        final button = find.widgetWithText(
          ElevatedButton,
          'Hapus Akun Permanen',
        );
        await tester.ensureVisible(button);
        expect(tester.widget<ElevatedButton>(button).onPressed, isNull);

        final confirmationField = find.byKey(
          const Key('deleteAccountConfirmation'),
        );
        await tester.ensureVisible(confirmationField);
        await tester.enterText(confirmationField, 'HAPUS');
        await tester.pump();
        expect(tester.widget<ElevatedButton>(button).onPressed, isNotNull);

        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(service.calls, 1);
        expect(find.text('Akun berhasil dihapus'), findsOneWidget);
      },
    );

    testWidgets('akun Google: konfirmasi diterima tanpa password', (
      tester,
    ) async {
      final service = _FakeDeletionService();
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
    });

    testWidgets('menampilkan pesan error dari layanan saat penghapusan gagal', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DeleteAccountPage(
            service: _FailingDeletionService(),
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
      await tester.pump();

      final button = find.widgetWithText(ElevatedButton, 'Hapus Akun Permanen');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(
        find.text('Sesi login sudah terlalu lama. Silakan masuk ulang.'),
        findsOneWidget,
      );
    });
  });
}
