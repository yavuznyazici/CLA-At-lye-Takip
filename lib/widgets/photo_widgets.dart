import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'app_scope.dart';

/// Uygulama klasöründeki fotoğrafı gösterir; dokununca tam ekran açar.
class StoredPhoto extends StatelessWidget {
  const StoredPhoto(this.name, {super.key, this.height = 220});

  final String name;
  final double height;

  @override
  Widget build(BuildContext context) =>
      FilePhoto(AppScope.of(context).photos.file(name), height: height);
}

/// Liste satırlarında küçük önizleme. Dokunma satıra aittir.
class PhotoThumb extends StatelessWidget {
  const PhotoThumb(this.name, {super.key, this.size = 64});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: Image.file(
      AppScope.of(context).photos.file(name),
      width: size,
      height: size,
      fit: BoxFit.cover,
      cacheWidth: (size * 3).round(),
      errorBuilder: (_, _, _) => SizedBox(
        width: size,
        height: size,
        child: const ColoredBox(
          color: AppColors.background,
          child: Icon(Icons.broken_image_outlined),
        ),
      ),
    ),
  );
}

class FilePhoto extends StatelessWidget {
  const FilePhoto(this.file, {super.key, this.height = 220});

  final File file;
  final double height;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => _PhotoViewer(file)),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.file(
        file,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        cacheWidth: 1200,
        errorBuilder: (_, _, _) => const _MissingPhoto(),
      ),
    ),
  );
}

class _MissingPhoto extends StatelessWidget {
  const _MissingPhoto();

  @override
  Widget build(BuildContext context) => Container(
    height: 80,
    alignment: Alignment.center,
    color: AppColors.background,
    child: const Text('Fotoğraf dosyası bulunamadı'),
  );
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer(this.file);

  final File file;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
    ),
    body: InteractiveViewer(
      maxScale: 6,
      child: Center(
        child: Image.file(
          file,
          errorBuilder: (_, _, _) => const _MissingPhoto(),
        ),
      ),
    ),
  );
}

/// Formdaki isteğe bağlı fotoğraf alanı.
class PhotoField extends StatelessWidget {
  const PhotoField({
    super.key,
    required this.file,
    required this.onPicked,
    required this.onRemoved,
  });

  /// Şu an seçili fotoğraf (kayıtlı veya yeni seçilmiş).
  final File? file;
  final ValueChanged<String> onPicked;
  final VoidCallback onRemoved;

  Future<void> _pick(BuildContext context, ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 88,
      );
      if (picked != null) onPicked(picked.path);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Fotoğraf alınamadı: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = file;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Fotoğraf (isteğe bağlı)',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (current != null) ...[
          FilePhoto(current),
          TextButton.icon(
            onPressed: onRemoved,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Fotoğrafı kaldır'),
          ),
        ],
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _pick(context, ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galeriden seç'),
            ),
            OutlinedButton.icon(
              onPressed: () => _pick(context, ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Fotoğraf çek'),
            ),
          ],
        ),
      ],
    );
  }
}
