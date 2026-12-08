import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../core/day.dart';
import 'jpg_encoder.dart';

/// JPG raporu dosyaya yazar ve Android paylaşım menüsünü açar
/// (WhatsApp ve diğer uygulamalar menüden seçilir).
class ReportSharer {
  const ReportSharer();

  Future<void> share(String day, ReportImage image) async {
    final directory = Directory(
      p.join(Directory.systemTemp.path, 'atolye_rapor'),
    );
    if (await directory.exists()) await directory.delete(recursive: true);
    await directory.create(recursive: true);

    final file = File(p.join(directory.path, 'AtolyeGunluk_$day.jpg'));
    await file.writeAsBytes(image.bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/jpeg')],
        subject: 'Atölye Günlük Raporu ${Day.format(day)}',
      ),
    );
  }
}
