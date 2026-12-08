import '../models/record.dart';

/// Form doğrulama kuralları. Hem arayüz hem veritabanı katmanı aynı
/// kuralları kullanır.
class Validators {
  const Validators._();

  static const int minEquipmentLength = 3;

  static const String equipmentHint = 'Uzun isim yaz Örn: FLU13';

  static String? equipment(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'EKİPMAN ADI BOŞ BIRAKILAMAZ! $equipmentHint';
    if (text.runes.length < minEquipmentLength) return equipmentHint;
    return null;
  }

  static String? location(String? value) =>
      _required(value, 'KONUM / PARK YERİ BOŞ BIRAKILAMAZ!');

  static String? crest(CrestStatus? value) => value == null
      ? 'CREST SEÇİLMEDİ! “Crest Var” veya “Crest Yok” seçin.'
      : null;

  static String? faultDescription(String? value) =>
      _required(value, 'ARIZA AÇIKLAMASI BOŞ BIRAKILAMAZ!');

  static String? jobDescription(String? value) =>
      _required(value, 'İŞ AÇIKLAMASI BOŞ BIRAKILAMAZ!');

  static String? noteDescription(String? value) =>
      _required(value, 'NOT AÇIKLAMASI BOŞ BIRAKILAMAZ!');

  static String? _required(String? value, String message) =>
      (value ?? '').trim().isEmpty ? message : null;
}

class ValidationException implements Exception {
  ValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}
