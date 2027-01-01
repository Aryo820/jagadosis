import 'package:aplikasi/utils/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

const ink = Color(0xFF132C49);
const positive = Color(0xFF006B60);
const sheet = Color(0xFFF4F7FC);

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
    required this.empty,
  });
  final String label;
  final int percent;
  final int total;
  final String empty;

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
                  total == 0 ? empty : '$total dosis tercatat',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textGrey,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (total > 0)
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
                      backgroundColor: sheet,
                    ),
                  ),
                  Text('$percent%', style: clockStyle(16, color: color)),
                ],
              ),
            )
          else
            const Icon(
              Icons.event_note_outlined,
              color: AppColors.textGrey,
              size: 28,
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
