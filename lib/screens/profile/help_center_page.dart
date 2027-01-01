import 'package:aplikasi/screens/schedule_style.dart';
import 'package:aplikasi/utils/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class HelpCenterPage extends StatelessWidget {
  const HelpCenterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: sheet,
      appBar: AppBar(
        title: Text(
          'Pusat Bantuan',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
            color: ink,
          ),
        ),
        backgroundColor: AppColors.surfaceWhite,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: ink,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pertanyaan umum',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16.0,
                fontWeight: FontWeight.bold,
                color: ink,
              ),
            ),
            const SizedBox(height: 12.0),

            _buildFaqTile(
              context,
              question: 'Bagaimana menambah jadwal obat?',
              answer:
                  'Anda dapat membuka tab "Obat" (ikon ketiga di bar navigasi bawah), lalu ketuk tombol "+ Tambah Obat" di sudut kanan bawah. Isi nama obat, dosis, frekuensi harian, hubungan dengan makanan, dan atur jam pengingat sebelum menyimpan.',
              icon: Icons.add_moderator_rounded,
            ),
            const SizedBox(height: 12.0),

            _buildFaqTile(
              context,
              question: 'Mengapa pengingat tidak muncul?',
              answer:
                  'Pastikan Anda telah mengizinkan notifikasi untuk JagaDosis di pengaturan HP Anda. Pada perangkat Android tertentu (terutama Xiaomi, Oppo, Vivo, Realme), Anda juga harus mengizinkan fitur "Mulai Otomatis" (Auto-start) dan menonaktifkan "Optimasi Baterai" (Battery Optimization) agar sistem tidak menghentikan aplikasi secara paksa.',
              icon: Icons.notifications_off_outlined,
            ),
            const SizedBox(height: 12.0),

            _buildFaqTile(
              context,
              question: 'Apakah data medis saya aman?',
              answer:
                  'Sangat aman. JagaDosis dirancang offline-first, artinya seluruh informasi profil, jadwal obat, riwayat konsumsi, dan kontak darurat Anda disimpan secara lokal di dalam penyimpanan terenkripsi HP Anda sendiri tanpa diunggah ke server mana pun.',
              icon: Icons.security_rounded,
            ),
            const SizedBox(height: 12.0),

            _buildFaqTile(
              context,
              question: 'Bagaimana melihat kepatuhan saya?',
              answer:
                  'Di halaman "Beranda", Anda dapat melihat persentase kepatuhan harian secara langsung dalam bentuk diagram lingkaran. Untuk analisis yang lebih mendalam, buka tab "Riwayat" untuk melihat catatan lengkap konsumsi obat Anda secara mingguan, bulanan, maupun tahunan.',
              icon: Icons.analytics_outlined,
            ),
            const SizedBox(height: 12.0),

            _buildFaqTile(
              context,
              question: 'Bagaimana memakai Kontak Darurat?',
              answer:
                  'Buka menu "Kontak Darurat" di profil Anda, lalu tambahkan kontak penting seperti keluarga dekat atau nomor klinik/dokter Anda. Kontak tersebut dapat dihubungi secara instan dengan menekan tombol telepon pada kartu kontak tersebut saat situasi mendesak.',
              icon: Icons.contact_emergency_outlined,
            ),
            const SizedBox(height: 32.0),

            // Versi aplikasi di bagian bawah
            Center(
              child: Text(
                'JagaDosis v1.0.0 • Offline-First Medication Companion',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textGrey.withAlpha(150),
                ),
              ),
            ),
            const SizedBox(height: 24.0),
          ],
        ),
      ),
    );
  }

  Widget _buildFaqTile(
    BuildContext context, {
    required String question,
    required String answer,
    required IconData icon,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,

      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          minTileHeight: 56,
          leading: Icon(icon, color: AppColors.medicalBlue, size: 20),

          title: Text(
            question,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: ink,
            ),
          ),
          iconColor: AppColors.medicalBlue,
          collapsedIconColor: AppColors.textGrey,
          children: [
            Padding(
              padding: const EdgeInsets.only(
                left: 20.0,
                right: 20.0,
                bottom: 16.0,
                top: 4.0,
              ),
              child: Text(
                answer,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textGrey,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
