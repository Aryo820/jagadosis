import 'package:aplikasi/screens/auth/login_page.dart';
import 'package:aplikasi/screens/auth/register_page.dart';
import 'package:aplikasi/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AuthService Google Sign-In error messages', () {
    test('memetakan GoogleSignInException ke pesan Indonesia yang ramah', () {
      expect(
        AuthService.messageFromGoogleException(
          const GoogleSignInException(
            code: GoogleSignInExceptionCode.clientConfigurationError,
          ),
        ),
        contains('Konfigurasi Google Sign-In'),
      );
      expect(
        AuthService.messageFromGoogleException(
          const GoogleSignInException(
            code: GoogleSignInExceptionCode.interrupted,
          ),
        ),
        contains('terganggu'),
      );
      expect(
        AuthService.messageFromGoogleException(
          const GoogleSignInException(
            code: GoogleSignInExceptionCode.unknownError,
          ),
        ),
        contains('Gagal masuk dengan Google'),
      );
    });

    test('memetakan account-exists-with-different-credential', () {
      final msg = AuthService.messageFromException(
        FirebaseAuthException(code: 'account-exists-with-different-credential'),
      );
      expect(msg, contains('metode masuk lain'));
    });
  });

  group('Auth UI Google Sign-In buttons', () {
    testWidgets('LoginPage menampilkan tombol Masuk dengan Google', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: LoginPage()));
      await tester.pumpAndSettle();

      expect(find.text('Masuk dengan Google'), findsOneWidget);
    });

    testWidgets('Pendaftaran email dan Google langsung aktif tanpa centang', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: RegisterPage()));
      await tester.pumpAndSettle();

      final googleText = find.text('Daftar dengan Google');
      expect(googleText, findsOneWidget);

      final buttonFinder = find.ancestor(
        of: googleText,
        matching: find.byType(OutlinedButton),
      );
      expect(find.byType(Checkbox), findsNothing);
      expect(find.text('Syarat & Ketentuan'), findsOneWidget);
      expect(find.text('Kebijakan Privasi'), findsOneWidget);
      final emailButton = find.widgetWithText(ElevatedButton, 'Daftar');
      expect(tester.widget<ElevatedButton>(emailButton).enabled, isTrue);
      expect(tester.widget<OutlinedButton>(buttonFinder).onPressed, isNotNull);
    });
  });
}
