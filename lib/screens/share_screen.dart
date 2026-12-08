import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/day.dart';
import '../data/records_repository.dart';
import '../report/jpg_encoder.dart';
import '../report/report_data.dart';
import '../report/report_renderer.dart';
import '../report/report_sharer.dart';
import '../theme/app_colors.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';

bool _sharing = false;

/// Günlük raporu tek bir uzun JPG olarak hazırlar ve Android paylaşım
/// menüsünü açar (WhatsApp menüden seçilir). Çift dokunmaya karşı korumalıdır.
Future<void> shareDayReport(BuildContext context, {String? day}) async {
  if (_sharing) return;
  _sharing = true;
  final repository = AppScope.of(context).repository;
  final messenger = ScaffoldMessenger.of(context);
  final root = Navigator.of(context, rootNavigator: true);
  var dialogOpen = true;
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 20),
              Expanded(child: Text('Rapor hazırlanıyor…')),
            ],
          ),
        ),
      ),
    ).whenComplete(() => dialogOpen = false),
  );
  void closeDialog() {
    if (dialogOpen) root.pop();
  }

  try {
    final reportDay = day ?? repository.today;
    final snapshot = await repository.snapshot(reportDay);
    final image = await const ReportRenderer().render(
      ReportData.fromSnapshot(snapshot),
    );
    closeDialog();
    await const ReportSharer().share(reportDay, image);
  } catch (error) {
    closeDialog();
    messenger.showSnackBar(
      SnackBar(content: Text('Rapor paylaşılamadı: $error')),
    );
  } finally {
    _sharing = false;
  }
}

/// Raporun önizlemesi. Paylaşmadan önce görmek için kullanılır.
class ShareScreen extends StatefulWidget {
  const ShareScreen({super.key, this.day});

  /// Boşsa bugünün raporu.
  final String? day;

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  RecordsRepository? _repository;
  StreamSubscription<void>? _subscription;
  ReportImage? _image;
  String? _reportDay;
  Object? _error;
  bool _building = false;
  bool _stale = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repository != null) return;
    _repository = AppScope.of(context).repository;
    _subscription = _repository!.changes.listen((_) => _build());
    _build();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _build() async {
    if (_building) {
      _stale = true;
      return;
    }
    _building = true;
    try {
      do {
        _stale = false;
        final repository = _repository!;
        final day = widget.day ?? repository.today;
        final snapshot = await repository.snapshot(day);
        final image = await const ReportRenderer().render(
          ReportData.fromSnapshot(snapshot),
        );
        if (!mounted) return;
        setState(() {
          _image = image;
          _reportDay = day;
          _error = null;
        });
      } while (_stale);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      _building = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return Scaffold(
      appBar: AppBar(title: const Text('Rapor Önizleme')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1FA855),
            ),
            onPressed: image == null || _error != null
                ? null
                : () => shareDayReport(context, day: widget.day),
            icon: const Icon(Icons.share),
            label: const Text('WhatsApp paylaş'),
          ),
        ),
      ),
      body: _error != null
          ? EmptyState(
              icon: Icons.error_outline,
              title: 'Rapor hazırlanamadı',
              message: '$_error',
            )
          : image == null
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 14),
                  Text('Rapor hazırlanıyor…'),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '${Day.formatLong(_reportDay!)}\n'
                  'Kişisel notlar ve arşivdeki işler rapora eklenmez. '
                  'Yakınlaştırmak için görsele dokunun.',
                  style: metaStyle,
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => _FullPreview(image),
                    ),
                  ),
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                    ),
                    child: _ReportPicture(image),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Çok uzun görseli ekran genişliğine indirerek çözer; bellek taşmaz.
class _ReportPicture extends StatelessWidget {
  const _ReportPicture(this.image);

  final ReportImage image;

  @override
  Widget build(BuildContext context) => Image(
    image: ResizeImage(
      MemoryImage(image.bytes),
      width: image.width < 900 ? image.width : 900,
      policy: ResizeImagePolicy.fit,
    ),
    width: double.infinity,
    fit: BoxFit.fitWidth,
    gaplessPlayback: true,
    errorBuilder: (_, _, _) =>
        const Center(child: Text('Önizleme gösterilemedi')),
  );
}

class _FullPreview extends StatelessWidget {
  const _FullPreview(this.image);

  final ReportImage image;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Önizleme')),
    body: InteractiveViewer(
      maxScale: 5,
      child: SingleChildScrollView(child: _ReportPicture(image)),
    ),
  );
}
