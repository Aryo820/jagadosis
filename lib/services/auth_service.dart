import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Pembungkus ringan di atas [FirebaseAuth] dan [GoogleSignIn] untuk
/// autentikasi email/kata sandi maupun akun Google.
///
/// Memusatkan proses daftar, masuk, reset kata sandi, dan keluar agar UI tidak
/// pernah menyentuh [FirebaseAuth] secara langsung, serta menerjemahkan
/// [FirebaseAuthException] dan [GoogleSignInException] menjadi pesan berbahasa
/// Indonesia yang ramah pengguna.
class AuthService {
  AuthService({FirebaseAuth? firebaseAuth})
    : _auth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  /// Menjamin [GoogleSignIn.instance.initialize] hanya dipanggil sekali per
  /// siklus hidup aplikasi sesuai kontrak google_sign_in v7.
  static Future<void>? _googleInitFuture;

  Future<void> _ensureGoogleSignInInitialized() async {
    final existing = _googleInitFuture;
    if (existing != null) {
      await existing;
      return;
    }
    final init = GoogleSignIn.instance.initialize();
    _googleInitFuture = init;
    try {
      await init;
    } catch (_) {
      _googleInitFuture = null;
      rethrow;
    }
  }

  /// Pengguna yang sedang login, atau null jika sedang tidak login.
  User? get currentUser => _auth.currentUser;

  /// Apakah ada sesi login aktif. Dipakai layanan yang hanya perlu tahu
  /// status login tanpa memegang objek [User] (misalnya penghapusan akun).
  bool get isSignedIn => _auth.currentUser != null;

  /// Mendaftarkan akun baru, menyimpan [name] sebagai nama tampilan, dan
  /// mengirim email verifikasi ke [email] agar alamat tersebut bisa dibuktikan
  /// milik pengguna.
  /// Melempar [FirebaseAuthException] jika gagal (misal email sudah dipakai).
  Future<User> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user!;
    await user.updateDisplayName(name);
    // Kirim email verifikasi selagi akun baru masih dalam keadaan login
    // (sendEmailVerification membutuhkan pengguna yang sudah terautentikasi).
    await user.sendEmailVerification();
    await user.reload();
    return _auth.currentUser ?? user;
  }

  /// Apakah pengguna yang login sudah mengonfirmasi alamat emailnya.
  /// Bernilai false jika sedang tidak login.
  bool get isEmailVerified => _auth.currentUser?.emailVerified ?? false;

  /// Mengirim ulang email verifikasi ke pengguna saat ini.
  /// Melempar [FirebaseAuthException] jika gagal (misal terlalu banyak permintaan).
  Future<void> sendEmailVerification() async {
    await _auth.currentUser?.sendEmailVerification();
  }

  /// Menyegarkan data pengguna saat ini dari server agar [isEmailVerified]
  /// mencerminkan verifikasi yang baru saja diselesaikan pengguna di browser.
  ///
  /// reload() hanya memperbarui flag [User.emailVerified] di sisi klien. Namun
  /// aturan keamanan Firestore membaca `email_verified` dari *token* ID, yang
  /// disimpan di cache (~1 jam) dan TIDAK ikut disegarkan oleh reload(). Tanpa
  /// memaksa token baru, pengguna yang baru terverifikasi tetap gagal pada setiap
  /// penulisan yang memerlukan verifikasi (misal menambah obat) dengan error
  /// permission-denied meski aplikasi mengira ia sudah terverifikasi.
  /// getIdToken(true) membuat token baru yang membawa klaim terbaru, sehingga
  /// aturan Firestore dan aplikasi menjadi selaras.
  Future<void> reloadCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.reload();
    await _auth.currentUser?.getIdToken(true);
  }

  /// Masuk (login) dengan [email] dan [password].
  /// Melempar [FirebaseAuthException] jika gagal (misal kata sandi salah).
  Future<User> login({required String email, required String password}) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return credential.user!;
  }

  /// Masuk atau mendaftar menggunakan akun Google.
  ///
  /// Mengembalikan `null` jika pengguna membatalkan pemilih akun Google.
  /// Melempar [GoogleSignInException] atau [FirebaseAuthException] jika gagal.
  Future<({User user, bool isNewUser})?> signInWithGoogle() async {
    await _ensureGoogleSignInInitialized();

    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      rethrow;
    }

    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const GoogleSignInException(
        code: GoogleSignInExceptionCode.clientConfigurationError,
        description:
            'ID token Google tidak tersedia. Pastikan konfigurasi OAuth di Firebase Console sudah lengkap.',
      );
    }

    final credential = GoogleAuthProvider.credential(idToken: idToken);
    final userCredential = await _auth.signInWithCredential(credential);
    final user = userCredential.user!;
    return (
      user: user,
      isNewUser: userCredential.additionalUserInfo?.isNewUser ?? false,
    );
  }

  /// Mengirim email reset kata sandi ke [email].
  /// Melempar [FirebaseAuthException] jika gagal (misal pengguna tidak ditemukan).
  Future<void> sendPasswordResetEmail(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }

  /// Apakah akun yang sedang login punya metode masuk email/kata sandi.
  ///
  /// Akun yang hanya masuk lewat Google tidak punya provider `password`,
  /// sehingga verifikasi ulangnya memakai pemilih akun Google.
  bool get hasPasswordProvider {
    final user = _auth.currentUser;
    if (user == null) return false;
    return user.providerData.any((p) => p.providerId == 'password');
  }

  /// Memverifikasi ulang pengguna email/kata sandi dengan [password] yang
  /// diketik saat itu juga.
  ///
  /// Kata sandi hanya dipakai untuk membuat kredensial Firebase dan tidak
  /// disimpan di mana pun. Email diambil dari akun yang sedang login, bukan
  /// dari input pengguna, agar kredensial selalu cocok dengan sesinya.
  /// Melempar [FirebaseAuthException] jika kata sandi salah, sesi hilang, atau
  /// jaringan bermasalah.
  Future<void> reauthenticateWithPassword(String password) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'requires-recent-login',
        message: 'Sesi login tidak ditemukan.',
      );
    }

    final email = user.email;
    if (email == null || email.isEmpty) {
      throw FirebaseAuthException(
        code: 'invalid-credential',
        message: 'Email akun tidak tersedia untuk verifikasi.',
      );
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );
    await user.reauthenticateWithCredential(credential);
  }

  /// Memverifikasi ulang pengguna lewat pemilih akun Google.
  ///
  /// Mengembalikan `false` jika pengguna membatalkan pemilih akun, sehingga
  /// pemanggil bisa membatalkan operasi sensitif (misalnya hapus akun) tanpa
  /// memperlakukannya sebagai error.
  /// Melempar [GoogleSignInException] atau [FirebaseAuthException] jika gagal.
  Future<bool> reauthenticateWithGoogle() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'requires-recent-login',
        message: 'Sesi login tidak ditemukan.',
      );
    }

    await _ensureGoogleSignInInitialized();

    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }

    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const GoogleSignInException(
        code: GoogleSignInExceptionCode.clientConfigurationError,
        description:
            'ID token Google tidak tersedia. Pastikan konfigurasi OAuth di Firebase Console sudah lengkap.',
      );
    }

    final credential = GoogleAuthProvider.credential(idToken: idToken);
    await user.reauthenticateWithCredential(credential);
    return true;
  }

  /// Menghapus akun Firebase Auth pengguna saat ini.
  ///
  /// Harus dipanggil setelah verifikasi ulang dan setelah data Firestore
  /// dihapus — kalau akun dihapus lebih dulu, sisa data tidak bisa diakses lagi.
  /// Melempar [FirebaseAuthException] jika gagal (misalnya sesi kedaluwarsa).
  Future<void> deleteCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.delete();
  }

  /// Mengeluarkan (logout) pengguna saat ini dari Firebase dan Google Sign-In.
  Future<void> signOut() async {
    await _auth.signOut();
    if (_googleInitFuture != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
  }

  /// Memetakan [GoogleSignInException] menjadi pesan berbahasa Indonesia yang ramah pengguna.
  static String messageFromGoogleException(GoogleSignInException e) {
    switch (e.code) {
      case GoogleSignInExceptionCode.interrupted:
        return 'Proses masuk Google terganggu. Silakan coba lagi.';
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Konfigurasi Google Sign-In belum lengkap. Pastikan SHA-1 dan google-services.json sudah diperbarui.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Tampilan masuk Google tidak tersedia saat ini.';
      default:
        return 'Gagal masuk dengan Google. Silakan coba lagi.';
    }
  }

  /// Memetakan [FirebaseAuthException] menjadi pesan berbahasa Indonesia yang ramah pengguna.
  static String messageFromException(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan.';
      case 'user-not-found':
        return 'Akun dengan email ini tidak ditemukan.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau kata sandi salah.';
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar. Silakan masuk.';
      case 'account-exists-with-different-credential':
        return 'Email ini sudah terdaftar dengan metode masuk lain. Silakan masuk dengan email dan kata sandi.';
      case 'weak-password':
        return 'Kata sandi terlalu lemah (minimal 6 karakter).';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet. Coba lagi.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi nanti.';
      case 'requires-recent-login':
        return 'Sesi Anda sudah terlalu lama. Silakan masuk ulang lalu coba lagi.';
      default:
        return 'Terjadi kesalahan. Silakan coba lagi.';
    }
  }
}
