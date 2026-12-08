import 'dart:math';
import 'dart:typed_data';

/// Rapor görselinin çözünürlüğü. Metin ve satırlar hiçbir zaman kesilmez ya da
/// küçültülmez; çok uzun raporlarda yalnızca piksel yoğunluğu düşer, görsel
/// uzar.
class ReportScale {
  const ReportScale._();

  /// Normal rapor: mantıksal genişliğin 2 katı (720 → 1440 piksel).
  static const double preferred = 2;

  /// Bellek bütçesi: RGB tampon en çok yaklaşık 90 MB (30 milyon piksel).
  static const int maxPixels = 30000000;

  /// JPEG biçimi 65535 pikselden uzun görsel taşıyamaz.
  static const int maxDimension = 60000;

  static double choose(double logicalWidth, double logicalHeight) {
    var scale = preferred;
    if (logicalWidth * logicalHeight * scale * scale > maxPixels) {
      // Okunabilirliği korumak için genişlik en az 1 kat (720 piksel).
      scale = max(1, sqrt(maxPixels / (logicalWidth * logicalHeight)));
    }
    if (logicalHeight * scale > maxDimension) {
      scale = maxDimension / logicalHeight;
    }
    return scale;
  }
}

/// RGBA bantlarını tek bir RGB tamponuna aktarır. Rapor, belleği korumak için
/// bantlar halinde çizilir; her bant buraya kopyalanıp serbest bırakılır.
class BandAssembler {
  const BandAssembler._();

  /// [rgba] içindeki [pixelCount] pikseli, [rgb] tamponunda [pixelOffset]
  /// pikselinden başlayarak yazar. Şeffaflık beyaz zemine karıştırılır.
  static void copyRgbaToRgb(
    Uint8List rgba,
    Uint8List rgb,
    int pixelOffset,
    int pixelCount,
  ) {
    var source = 0;
    var target = pixelOffset * 3;
    for (var i = 0; i < pixelCount; i++) {
      final alpha = rgba[source + 3];
      if (alpha == 255) {
        rgb[target] = rgba[source];
        rgb[target + 1] = rgba[source + 1];
        rgb[target + 2] = rgba[source + 2];
      } else {
        final inverse = 255 - alpha;
        rgb[target] = (rgba[source] * alpha + 255 * inverse) ~/ 255;
        rgb[target + 1] = (rgba[source + 1] * alpha + 255 * inverse) ~/ 255;
        rgb[target + 2] = (rgba[source + 2] * alpha + 255 * inverse) ~/ 255;
      }
      source += 4;
      target += 3;
    }
  }
}
