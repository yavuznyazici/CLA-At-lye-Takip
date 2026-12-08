import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

/// Fotoğrafları uygulamanın kendi klasöründe saklar. Veritabanında yalnızca
/// dosya adı tutulur; galerideki asıl fotoğraf silinse bile kopya kalır.
class PhotoStore {
  PhotoStore(this.directory);

  final Directory directory;
  final Random _random = Random();

  File file(String name) => File(p.join(directory.path, name));

  /// [sourcePath] dosyasını kopyalar ve yeni dosya adını döndürür.
  Future<String> import(String sourcePath) async {
    final source = File(sourcePath);
    if (!await source.exists() || await source.length() == 0) {
      throw const FileSystemException('Seçilen fotoğraf okunamadı');
    }
    await directory.create(recursive: true);
    var extension = p.extension(sourcePath).toLowerCase();
    if (extension.isEmpty || extension.length > 5) extension = '.jpg';
    final name =
        '${DateTime.now().microsecondsSinceEpoch}_'
        '${_random.nextInt(1 << 20)}$extension';

    // Önce geçici ada kopyalanır; yarım kalan kopya asla kayda bağlanmaz.
    final temporary = File(p.join(directory.path, '$name.part'));
    await source.copy(temporary.path);
    await temporary.rename(file(name).path);
    return name;
  }

  Future<void> delete(String name) async {
    final target = file(name);
    if (await target.exists()) await target.delete();
  }
}
