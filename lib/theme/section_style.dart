import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Ana ekrandaki dört bölümün başlığı, simgesi ve rengi.
enum SectionStyle {
  fault(
    'Açık Arızalar',
    Icons.build_circle_outlined,
    AppColors.fault,
    AppColors.faultDark,
    AppColors.faultSoft,
  ),
  done(
    'Tamamlanan İşler',
    Icons.task_alt,
    AppColors.done,
    AppColors.doneDark,
    AppColors.doneSoft,
  ),
  pending(
    'Bekleyen İşler',
    Icons.pending_actions,
    AppColors.pending,
    AppColors.pendingDark,
    AppColors.pendingSoft,
  ),
  note(
    'Kişisel Notlar',
    Icons.sticky_note_2_outlined,
    AppColors.note,
    AppColors.noteDark,
    AppColors.noteSoft,
  );

  const SectionStyle(this.title, this.icon, this.color, this.dark, this.soft);

  final String title;
  final IconData icon;
  final Color color;
  final Color dark;
  final Color soft;
}
