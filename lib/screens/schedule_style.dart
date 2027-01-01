import 'package:aplikasi/utils/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

const ink = Color(0xFF132C49);
const positive = Color(0xFF006B60);
const sheet = Color(0xFFF4F7FC);
const mutedInk = Color(0xFF53657A);
const fieldOutline = Color(0xFF8193A9);
const danger = Color(0xFFB3261E);
const authSurface = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.all(Radius.circular(20)),
);
const settingsDivider = Divider(
  height: 1,
  indent: 68,
  endIndent: 16,
  color: Color(0xFFE3E9F1),
);

// Titik pemenggalan ini hanya untuk tampilan, bukan nilai profil atau pembaca layar.
String wrapEmail(String address) {
  final at = address.indexOf('@');
  if (at < 0) return address;
  return '${address.substring(0, at).replaceAll('.', '.\u200b')}@\u200b${address.substring(at + 1)}';
}

// Nilai lama tetap dipakai saat menyimpan dan mencocokkan pilihan.
String medicineLabel(String value) => switch (value) {
  'Sebelum Makan' => 'Sebelum makan',
  'Sesudah Makan' => 'Sesudah makan',
  'Bersama Makanan' => 'Bersama makanan',
  'Sebelum Tidur' => 'Sebelum tidur',
  '1x Sehari' ||
  '2x Sehari' ||
  '3x Sehari' ||
  '4x Sehari' => value.toLowerCase(),
  _ => value,
};

const actionShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(12)),
);

TextStyle heading(double size) => GoogleFonts.plusJakartaSans(
  fontWeight: FontWeight.w700,
  fontSize: size,
  color: ink,
);

TextStyle clockStyle(double size, {Color color = AppColors.medicalBlue}) =>
    GoogleFonts.inter(
      fontSize: size,
      color: color,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

class AdherencePanel extends StatelessWidget {
  const AdherencePanel({
    super.key,
    required this.label,
    required this.percent,
    required this.total,
    required this.taken,
  });
  final String label;
  final int percent;
  final int total;
  final int taken;

  @override
  Widget build(BuildContext context) {
    final color = percent == 0 ? AppColors.medicalBlue : positive;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: heading(16)),
                const SizedBox(height: 5),
                Text(
                  '$taken dari $total dosis diminum',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textGrey,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox.square(
            dimension: 64,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CircularProgressIndicator(
                    value: percent / 100,
                    strokeWidth: 5,
                    color: color,
                    backgroundColor: const Color(0xFFCCD9EA),
                  ),
                ),
                Text('$percent%', style: clockStyle(16, color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LoadFailure extends StatelessWidget {
  const LoadFailure(this.retry, {super.key});
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      children: [
        Text('Data gagal dimuat', style: heading(16)),
        TextButton(onPressed: retry, child: const Text('Coba lagi')),
      ],
    ),
  );
}
