import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// JPG'ye çevrilecek ham RGB pikselleri. Tampon kopyalanmadan başka bir
/// isolate'a devredilir (büyük raporlarda bellek ikiye katlanmaz).
class RgbImageJob {
  const RgbImageJob(this.data, this.width, this.height);

  final TransferableTypedData data;
  final int width;
  final int height;
}

/// Bitmiş rapor görseli.
class ReportImage {
  const ReportImage(this.bytes, this.width, this.height);

  final Uint8List bytes;
  final int width;
  final int height;
}

/// Ham RGB piksellerini JPG'ye çevirir. Arayüzü dondurmamak için ayrı bir
/// isolate içinde (`compute`) çalıştırılır.
Uint8List encodeRgbJpg(RgbImageJob job) {
  final bytes = job.data.materialize().asUint8List();
  final image = img.Image.fromBytes(
    width: job.width,
    height: job.height,
    bytes: bytes.buffer,
    bytesOffset: bytes.offsetInBytes,
    numChannels: 3,
    order: img.ChannelOrder.rgb,
  );
  return img.encodeJpg(image, quality: 92);
}
