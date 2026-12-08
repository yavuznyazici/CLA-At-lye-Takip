import 'dart:ui';

/// Kırmızı yalnızca vurgu rengidir; yüzeyler açık, metinler koyudur.
class AppColors {
  const AppColors._();

  static const Color primary = Color(0xFFC62828);
  static const Color primaryDark = Color(0xFF8E1B1B);
  static const Color primarySoft = Color(0xFFFDECEC);
  static const Color background = Color(0xFFF5F6F8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE3E5E9);
  static const Color textStrong = Color(0xFF16181C);
  static const Color textBody = Color(0xFF30343B);
  static const Color textMuted = Color(0xFF6B717B);
  static const Color error = Color(0xFFB00020);
  static const Color success = Color(0xFF2E7D32);

  // Bölüm renkleri: arıza kırmızı, tamamlanan yeşil, bekleyen altın, not mavi.
  static const Color fault = Color(0xFFC62828);
  static const Color faultDark = Color(0xFF8E1B1B);
  static const Color faultSoft = Color(0xFFFDECEC);
  static const Color done = Color(0xFF2E7D32);
  static const Color doneDark = Color(0xFF1B5E20);
  static const Color doneSoft = Color(0xFFE8F5E9);
  static const Color pending = Color(0xFFB7791F);
  static const Color pendingDark = Color(0xFF7A5200);
  static const Color pendingSoft = Color(0xFFFFF4D6);
  static const Color note = Color(0xFF1565C0);
  static const Color noteDark = Color(0xFF0D47A1);
  static const Color noteSoft = Color(0xFFE3F0FD);
}
