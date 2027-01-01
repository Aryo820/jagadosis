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
              steps: const [
                'Buka tab Obat (ikon ketiga di bawah), lalu ketuk Tambah obat.',
                'Isi nama, dosis, frekuensi, dan waktu minum obat.',
                'Atur jam pengingat, lalu ketuk Simpan\u00a0obat.',
              ],
              icon: Icons.medication_outlined,
            ),
            const SizedBox(height: 12.0),

            _buildFaqTile(
              context,
              question: 'Pengingat tidak muncul',
              steps: const [
                'Izinkan notifikasi JagaDosis di pengaturan ponsel.',
                'Pada Android tertentu, terutama Xiaomi, Oppo, Vivo, dan Realme, aktifkan Mulai Otomatis (Auto-start) dan matikan Optimasi Baterai (Battery Optimization) agar sistem tidak menghentikan aplikasi.',
              ],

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
              steps: const [
                'Buka Profil, lalu pilih Kontak darurat.',
                'Tambahkan nomor keluarga, klinik, atau dokter.',
                'Saat darurat, ketuk ikon telepon di samping nomor untuk menghubungi kontak.',
              ],
              icon: Icons.phone_in_talk_outlined,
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
    String? answer,
    List<String> steps = const [],
    required IconData icon,
  }) {
    assert(answer == null ? steps.isNotEmpty : steps.isEmpty);
    final body = GoogleFonts.inter(
      fontSize: 14,
      color: AppColors.textGrey,
      height: 1.5,
    );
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
              padding: EdgeInsets.only(
                left: answer == null ? 26 : 52,
                right: 20.0,
                bottom: 16.0,
                top: 4.0,
              ),
              child: answer != null
                  ? Text(answer, style: body)
                  : Column(
                      spacing: 12,
                      children: [
                        for (final (i, step) in steps.indexed)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 26,
                                child: Text(
                                  '${i + 1}.',
                                  style: body.copyWith(
                                    color: AppColors.medicalBlue,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Expanded(child: Text(step, style: body)),
                            ],
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
