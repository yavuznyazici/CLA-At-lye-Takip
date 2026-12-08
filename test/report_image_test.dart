import 'dart:isolate';
import 'dart:typed_data';

import 'package:atolye_gunluk/report/jpg_encoder.dart';
import 'package:atolye_gunluk/report/report_scale.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  group('rapor ölçeği', () {
    test('normal rapor 2 kat çözünürlükte kalır', () {
      expect(ReportScale.choose(720, 1500), 2);
      expect(ReportScale.choose(720, 5000), 2);
    });

    test('çok uzun rapor kesilmez, yalnızca çözünürlük düşer', () {
      final scale = ReportScale.choose(720, 12000);
      expect(scale, lessThan(2));
      expect(scale, greaterThanOrEqualTo(1));
      final pixels = 720 * scale * 12000 * scale;
      expect(pixels, lessThanOrEqualTo(ReportScale.maxPixels * 1.001));
    });

    test('bellek bütçesi aşılmaz, genişlik en az 720 piksel kalır', () {
      for (final height in [3000.0, 8000.0, 15000.0, 30000.0, 40000.0]) {
        final scale = ReportScale.choose(720, height);
        expect(scale, greaterThanOrEqualTo(1), reason: '$height');
        if (scale > 1) {
          expect(
            720 * scale * height * scale,
            lessThanOrEqualTo(ReportScale.maxPixels * 1.001),
          );
        }
      }
    });

    test('JPEG boyut sınırı aşılmaz', () {
      final scale = ReportScale.choose(720, 70000);
      expect(70000 * scale, lessThanOrEqualTo(ReportScale.maxDimension));
    });
  });

  group('bant birleştirme', () {
    test('RGBA bantları tek RGB tamponuna doğru yazılır', () {
      const width = 4;
      const height = 6;
      final rgb = Uint8List(width * height * 3);
      // İki bant: ilk 4 satır kırmızı, son 2 satır mavi.
      Uint8List band(int rows, List<int> color) {
        final data = Uint8List(width * rows * 4);
        for (var i = 0; i < width * rows; i++) {
          data.setRange(i * 4, i * 4 + 4, [...color, 255]);
        }
        return data;
      }

      BandAssembler.copyRgbaToRgb(band(4, [255, 0, 0]), rgb, 0, width * 4);
      BandAssembler.copyRgbaToRgb(
        band(2, [0, 0, 255]),
        rgb,
        width * 4,
        width * 2,
      );
      expect(rgb.sublist(0, 3), [255, 0, 0]);
      expect(rgb.sublist((width * 4 - 1) * 3, width * 4 * 3), [255, 0, 0]);
      expect(rgb.sublist(width * 4 * 3, width * 4 * 3 + 3), [0, 0, 255]);
      expect(rgb.sublist(rgb.length - 3), [0, 0, 255]);
    });

    test('şeffaf pikseller beyaza karışır', () {
      final rgb = Uint8List(3);
      BandAssembler.copyRgbaToRgb(Uint8List.fromList([0, 0, 0, 0]), rgb, 0, 1);
      expect(rgb, [255, 255, 255]);
    });
  });

  group('JPG kodlama', () {
    test('uzun görsel doğru boyutta tek JPG olur', () {
      const width = 720;
      const height = 4000;
      final rgb = Uint8List(width * height * 3)..fillRange(0, width * height * 3, 255);
      // Son satırlara siyah şerit: en alttaki içerik kaybolmamalı.
      for (var y = height - 20; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final o = (y * width + x) * 3;
          rgb[o] = 0;
          rgb[o + 1] = 0;
          rgb[o + 2] = 0;
        }
      }
      final jpg = encodeRgbJpg(
        RgbImageJob(TransferableTypedData.fromList([rgb]), width, height),
      );
      final decoded = img.decodeJpg(jpg)!;
      expect(decoded.width, width);
      expect(decoded.height, height);
      final bottom = decoded.getPixel(width ~/ 2, height - 5);
      expect(bottom.r, lessThan(40), reason: 'alt şerit görünür kalmalı');
      final top = decoded.getPixel(width ~/ 2, 5);
      expect(top.r, greaterThan(230));
    });
  });
}
