import 'package:aplikasi/screens/auth/login_page.dart';
import 'package:aplikasi/services/account_deletion_service.dart';
import 'package:aplikasi/services/auth_service.dart';
import 'package:aplikasi/utils/app_colors.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

/// Halaman konfirmasi penghapusan akun permanen.
///
/// Pengguna cukup mengetik `HAPUS`; akun email/kata sandi tidak diminta kata
/// sandi. Akun Google diverifikasi lewat pemilih akun Google saat melanjutkan.
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({
    super.key,
    this.service,
    this.isGoogleAccountOverride,
  });

  /// Layanan penghapusan; bisa diganti tiruan saat pengujian.
  final AccountDeletionService? service;

  /// Memaksa jenis akun saat pengujian agar tidak perlu menyentuh Firebase.
  final bool? isGoogleAccountOverride;

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  static const Color _danger = Color(0xFFEB5757);

  final _confirmationController = TextEditingController();

  late final AccountDeletionService _service =
      widget.service ?? AccountDeletionService();
  late final bool _isGoogleAccount;

  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _isGoogleAccount = widget.isGoogleAccountOverride ?? _detectGoogleAccount();
    _confirmationController.addListener(_refreshFormState);
  }

  @override
  void dispose() {
    _confirmationController.dispose();
    super.dispose();
  }

  /// Akun Google murni tidak punya provider `password`, sehingga diverifikasi
  /// lewat pemilih akun Google, bukan kata sandi.
  bool _detectGoogleAccount() {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return false;
      return !user.providerData.any((p) => p.providerId == 'password');
    } catch (_) {
      return false;
    }
  }

  void _refreshFormState() {
    if (mounted) setState(() {});
  }

  bool get _isConfirmationCorrect =>
      _confirmationController.text.trim().toUpperCase() == 'HAPUS';

  bool get _canDelete => !_isDeleting && _isConfirmationCorrect;

  Future<void> _deleteAccount() async {
    if (!_canDelete) return;

    setState(() => _isDeleting = true);
    try {
      await _service.deleteAccount();
      if (!mounted) return;

      // Hentikan indikator loading sebelum dialog sukses tampil; kalau tidak,
      // spinner di belakang dialog terus beranimasi.
      setState(() => _isDeleting = false);

      await _showSuccessDialog();
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginPage()),
        (route) => false,
      );
    } on AccountDeletionException catch (e) {
      _showError(e.message);
    } on FirebaseAuthException catch (e) {
      _showError(AuthService.messageFromException(e));
    } on GoogleSignInException catch (e) {
      _showError(AuthService.messageFromGoogleException(e));
    } catch (_) {
      _showError(
        'Gagal menghapus akun. Periksa koneksi internet lalu coba lagi.',
      );
    } finally {
      if (mounted && _isDeleting) {
        setState(() => _isDeleting = false);
      }
    }
  }

  Future<void> _showSuccessDialog() {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Akun berhasil dihapus'),
          content: const Text(
            'Semua data Anda telah dihapus permanen. Terima kasih telah '
            'menggunakan JagaDosis.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Mengerti'),
            ),
          ],
        );
      },
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: _danger));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isDeleting,
      child: Scaffold(
        backgroundColor: AppColors.backgroundBlue,
        appBar: AppBar(
          title: Text(
            'Hapus Akun',
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          backgroundColor: AppColors.surfaceWhite,
          elevation: 0.5,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textDark,
              size: 20,
            ),
            onPressed: _isDeleting ? null : () => Navigator.pop(context),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildWarningCard(),
              const SizedBox(height: 20.0),
              _buildConfirmationCard(),
              const SizedBox(height: 24.0),
              _buildDeleteButton(),
              const SizedBox(height: 16.0),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWarningCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0F0),
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: _danger.withAlpha(90)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: _danger,
                size: 22.0,
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: Text(
                  'Tindakan ini permanen',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16.0,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12.0),
          _bullet('Profil dan data diri'),
          _bullet('Semua data obat beserta jadwalnya'),
          _bullet('Seluruh riwayat minum obat'),
          _bullet('Alarm dan pengingat yang sudah dijadwalkan'),
          const SizedBox(height: 12.0),
          Text(
            'Data yang sudah dihapus tidak bisa dikembalikan.',
            style: GoogleFonts.inter(
              fontSize: 13.0,
              fontWeight: FontWeight.w600,
              color: _danger,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text(
        '•  $text',
        style: GoogleFonts.inter(
          fontSize: 13.5,
          color: AppColors.textDark,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _buildConfirmationCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(50)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Konfirmasi',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16.0,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12.0),
          if (_isGoogleAccount) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.account_circle_outlined,
                  color: AppColors.medicalBlue,
                  size: 20.0,
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: Text(
                    'Akun ini terhubung dengan Google. Saat melanjutkan, '
                    'Anda akan diminta memilih akun Google untuk verifikasi.',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      color: AppColors.textGrey,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16.0),
          ],
          Text.rich(
            TextSpan(
              text: 'Ketik ',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: AppColors.textGrey,
                height: 1.45,
              ),
              children: [
                TextSpan(
                  text: 'HAPUS',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: _danger,
                  ),
                ),
                const TextSpan(
                  text: ' pada kolom di bawah untuk mengaktifkan tombol hapus.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 8.0),
          TextField(
            key: const Key('deleteAccountConfirmation'),
            controller: _confirmationController,
            enabled: !_isDeleting,
            textCapitalization: TextCapitalization.characters,
            style: GoogleFonts.inter(
              fontSize: 14.0,
              color: AppColors.textDark,
              fontWeight: FontWeight.w600,
            ),
            decoration: _fieldDecoration(
              hint: 'HAPUS',
              prefixIcon: Icons.edit_outlined,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData prefixIcon,
  }) {
    OutlineInputBorder border(Color color, {double width = 1.0}) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.0),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(
        fontSize: 14.0,
        color: AppColors.textGrey.withAlpha(178),
      ),
      prefixIcon: Icon(prefixIcon, color: AppColors.textGrey, size: 20.0),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16.0,
        vertical: 16.0,
      ),
      border: border(AppColors.outlineVariant),
      enabledBorder: border(AppColors.outlineVariant),
      disabledBorder: border(AppColors.outlineVariant.withAlpha(100)),
      focusedBorder: border(AppColors.medicalBlue, width: 1.5),
    );
  }

  Widget _buildDeleteButton() {
    return SizedBox(
      width: double.infinity,
      height: 52.0,
      child: ElevatedButton.icon(
        onPressed: _canDelete ? _deleteAccount : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: _danger,
          foregroundColor: AppColors.surfaceWhite,
          disabledBackgroundColor: _danger.withAlpha(50),
          disabledForegroundColor: AppColors.surfaceWhite.withAlpha(170),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.0),
          ),
        ),
        icon: _isDeleting
            ? const SizedBox(
                width: 20.0,
                height: 20.0,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.surfaceWhite,
                  ),
                ),
              )
            : const Icon(Icons.delete_forever_rounded, size: 20.0),
        label: Text(
          _isDeleting ? 'Menghapus Akun...' : 'Hapus Akun Permanen',
          style: GoogleFonts.inter(fontSize: 16.0, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
