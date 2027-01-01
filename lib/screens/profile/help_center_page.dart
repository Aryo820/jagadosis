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
          'Pusat bantuan',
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
              question: 'Cara menambah obat',
              answer:
                  '1. Buka tab Obat (ikon ketiga di bawah), lalu ketuk Tambah obat.\n\n'
                  '2. Isi nama, dosis, frekuensi harian, dan hubungan dengan makanan.\n\n'
                  '3. Atur jam pengingat, lalu ketuk Simpan obat.',
              icon: Icons.add_moderator_rounded,
            ),
            const SizedBox(height: 12.0),

            _buildFaqTile(
              context,
              question: 'Pengingat tidak muncul',
              answer:
                  '1. Izinkan notifikasi JagaDosis di pengaturan ponsel.\n\n'
                  '2. Pada Android tertentu, terutama Xiaomi, Oppo, Vivo, dan Realme, aktifkan Mulai Otomatis (Auto-start) dan matikan Optimasi Baterai (Battery Optimization) agar sistem tidak menghentikan aplikasi.',
              icon: Icons.notifications_off_outlined,
            ),
            const SizedBox(height: 12.0),

            _buildFaqTile(
              context,
              question: 'Keamanan data medis',
              answer:
                  'Sangat aman. JagaDosis dirancang offline-first, artinya seluruh informasi profil, jadwal obat, riwayat konsumsi, dan kontak darurat Anda disimpan secara lokal di dalam penyimpanan terenkripsi HP Anda sendiri tanpa diunggah ke server mana pun.',
              icon: Icons.security_rounded,
            ),
            const SizedBox(height: 12.0),

            _buildFaqTile(
              context,
              question: 'Cara melihat kepatuhan',
              answer:
                  'Beranda menampilkan persentase kepatuhan harian dalam diagram lingkaran.\n\n'
                  'Buka tab Riwayat untuk melihat catatan konsumsi obat per minggu, bulan, atau tahun.',
              icon: Icons.analytics_outlined,
            ),
            const SizedBox(height: 12.0),

            _buildFaqTile(
              context,
              question: 'Kontak darurat',
              answer:
                  '1. Buka Profil, lalu pilih Kontak darurat.\n\n'
                  '2. Tambahkan nomor keluarga, klinik, atau dokter.\n\n'
                  '3. Saat darurat, ketuk ikon telepon di samping nomor untuk menghubungi kontak.',
              icon: Icons.contact_emergency_outlined,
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
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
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
