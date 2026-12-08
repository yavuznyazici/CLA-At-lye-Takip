import 'package:material_ui/material_ui.dart';

import '../models/record.dart';
import '../theme/app_colors.dart';

/// Zorunlu alan hataları için büyük, kalın, kırmızı uyarı.
class ValidationBanner extends StatelessWidget {
  const ValidationBanner(this.messages, {super.key});

  final List<String> messages;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.error,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_rounded, color: Colors.white, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final message in messages)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      message,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        height: 1.25,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
  });

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(icon, size: 56, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Sade, kenarlıklı kart.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 12, 2, 10),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: AppColors.primaryDark,
      ),
    ),
  );
}

/// Ekipman adı solda ve büyük; konum · tarih · Crest aynı satırda sağda,
/// küçük ve gri. Crest Var yeşil, Crest Yok kırmızıdır. Dar ekranda yalnızca
/// konum "…" ile kısalır; tarih ve Crest her zaman görünür.
class FaultTitleRow extends StatelessWidget {
  const FaultTitleRow({
    super.key,
    required this.title,
    required this.location,
    required this.date,
    required this.crest,
  });

  final String title;
  final String location;

  /// `05.12.2026`
  final String date;
  final CrestStatus? crest;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textStrong,
            ),
          ),
        ),
        const SizedBox(width: 10),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              if (location.isNotEmpty)
                Flexible(
                  child: Text(
                    location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _metaSmall,
                  ),
                ),
              Text(
                location.isNotEmpty ? ' · $date' : date,
                maxLines: 1,
                style: _metaSmall,
              ),
              if (crest != null) ...[
                const Text(' · ', style: _metaSmall),
                Text(
                  crest!.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: crestColor(crest!),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

const TextStyle _metaSmall = TextStyle(
  fontSize: 12.5,
  color: AppColors.textMuted,
);

/// Crest Var yeşil, Crest Yok kırmızı.
Color crestColor(CrestStatus crest) =>
    crest == CrestStatus.present ? AppColors.done : AppColors.fault;

const TextStyle bodyStyle = TextStyle(
  fontSize: 15.5,
  height: 1.35,
  color: AppColors.textBody,
);

const TextStyle metaStyle = TextStyle(fontSize: 13, color: AppColors.textMuted);

/// Alt gezinme çubuğunun ve ekle düğmesinin altında içerik kalmasın diye
/// liste boşluğu.
EdgeInsets listPadding(BuildContext context, {bool hasFab = true}) =>
    EdgeInsets.fromLTRB(
      16,
      12,
      16,
      (hasFab ? 96 : 24) + MediaQuery.paddingOf(context).bottom,
    );
