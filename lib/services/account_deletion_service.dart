import 'dart:io';

import 'package:aplikasi/database/preference_handler.dart';
import 'package:aplikasi/repositories/history_repository.dart';
import 'package:aplikasi/repositories/medicine_repository.dart';
import 'package:aplikasi/repositories/user_profile_repository.dart';
import 'package:aplikasi/services/auth_service.dart';
import 'package:aplikasi/services/notification_service.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Kegagalan yang pesannya sudah siap ditampilkan ke pengguna saat proses
/// penghapusan akun, misalnya verifikasi Google dibatalkan atau sesi habis.
class AccountDeletionException implements Exception {
  const AccountDeletionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Mengatur penghapusan akun secara permanen: verifikasi ulang identitas,
/// hapus data Firestore, hapus akun Firebase Auth, lalu bersihkan data di
/// perangkat.
///
/// Verifikasi selalu menjadi langkah pertama: akun email/kata sandi wajib
/// memasukkan kata sandi, akun Google memilih akunnya lewat Google Sign-In.
/// Data apa pun tidak boleh dihapus sebelum verifikasi berhasil.
///
/// Urutannya sengaja data dulu baru akun: kalau akun dihapus lebih awal,
/// dokumen Firestore yang tersisa menjadi yatim karena tidak ada sesi yang
/// bisa menghapusnya lagi.
class AccountDeletionService {
  AccountDeletionService({
    AuthService? authService,
    MedicineRepository? medicineRepository,
    HistoryRepository? historyRepository,
    UserProfileRepository? profileRepository,
    NotificationService? notificationService,
  }) : _authServiceOverride = authService,
       _medicineRepositoryOverride = medicineRepository,
       _historyRepositoryOverride = historyRepository,
       _profileRepositoryOverride = profileRepository,
       _notificationServiceOverride = notificationService;

  final AuthService? _authServiceOverride;
  final MedicineRepository? _medicineRepositoryOverride;
  final HistoryRepository? _historyRepositoryOverride;
  final UserProfileRepository? _profileRepositoryOverride;
  final NotificationService? _notificationServiceOverride;

  // Dibuat saat benar-benar dipakai, supaya pengujian bisa memakai layanan
  // tiruan tanpa perlu inisialisasi Firebase.
  late final AuthService _auth = _authServiceOverride ?? AuthService();
  late final MedicineRepository _medicines =
      _medicineRepositoryOverride ?? MedicineRepository();
  late final HistoryRepository _histories =
      _historyRepositoryOverride ?? HistoryRepository();
  late final UserProfileRepository _profile =
      _profileRepositoryOverride ?? UserProfileRepository();
  late final NotificationService _notifications =
      _notificationServiceOverride ?? NotificationService();

  /// Apakah akun yang sedang login diverifikasi dengan kata sandi.
  ///
  /// Halaman konfirmasi memakai nilai ini untuk menentukan apakah kolom kata
  /// sandi perlu ditampilkan. Akun Google murni bernilai `false` dan
  /// diverifikasi lewat pemilih akun Google.
  bool get requiresPassword => _auth.hasPasswordProvider;

  /// Menghapus akun pengguna yang sedang login secara permanen.
  ///
  /// [password] wajib diisi untuk akun email/kata sandi dan diabaikan untuk
  /// akun Google. Verifikasi dilakukan sebelum data Firestore disentuh, jadi
  /// kata sandi salah atau pemilih akun Google yang dibatalkan tidak
  /// menghapus apa pun.
  Future<void> deleteAccount({String? password}) async {
    if (!_auth.isSignedIn) {
      throw const AccountDeletionException(
        'Sesi login sudah berakhir. Silakan masuk kembali.',
      );
    }

    await _reauthenticate(password: password);

    await _medicines.deleteAllForUser();
    await _histories.deleteAllForUser();
    await _profile.deleteProfile();

    // Akun dihapus paling akhir: setelah ini tidak ada lagi sesi yang bisa
    // dipakai untuk membersihkan data yang tersisa.
    try {
      await _auth.deleteCurrentUser();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw const AccountDeletionException(
          'Data akun sudah dihapus, tetapi akun belum bisa dihapus karena '
          'sesi login sudah terlalu lama. Silakan keluar, masuk lagi, lalu '
          'ulangi hapus akun.',
        );
      }
      rethrow;
    }

    await _cleanupDevice();
  }

  /// Memastikan identitas pengguna masih segar sebelum data dihapus.
  ///
  /// Akun email/kata sandi memakai [password] yang baru diketik, sedangkan
  /// akun Google memakai pemilih akun. Kalau verifikasi gagal atau dibatalkan,
  /// exception dilempar di sini sehingga pemanggil berhenti sebelum menghapus
  /// data apa pun.
  Future<void> _reauthenticate({String? password}) async {
    if (_auth.hasPasswordProvider) {
      final value = password ?? '';
      if (value.isEmpty) {
        throw const AccountDeletionException(
          'Masukkan kata sandi akun Anda untuk melanjutkan.',
        );
      }
      await _auth.reauthenticateWithPassword(value);
      return;
    }

    final verified = await _auth.reauthenticateWithGoogle();
    if (!verified) {
      throw const AccountDeletionException(
        'Verifikasi Google dibatalkan. Akun tidak dihapus.',
      );
    }
  }

  /// Membersihkan jejak akun di perangkat ini. Best-effort: akun di server
  /// sudah terhapus, jadi kegagalan membersihkan file/preferensi tidak boleh
  /// ditampilkan sebagai kegagalan penghapusan akun.
  Future<void> _cleanupDevice() async {
    try {
      await _notifications.cancelAll();
    } catch (_) {}
    try {
      await _deleteProfilePhotoFile();
    } catch (_) {}
    try {
      await PreferenceHandler.logOut();
    } catch (_) {}
  }

  /// Menghapus file foto profil yang tersimpan lokal. Path-nya hanya ada di
  /// SharedPreferences; salinan di perangkat tidak ikut terhapus saat akun
  /// Firestore dihapus.
  Future<void> _deleteProfilePhotoFile() async {
    final path = PreferenceHandler.profilePhoto;
    if (path == null || path.isEmpty) return;

    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
