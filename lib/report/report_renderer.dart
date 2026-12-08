import 'dart:isolate';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../core/day.dart';
import '../models/record.dart';
import '../theme/app_colors.dart';
import 'jpg_encoder.dart';
import 'report_data.dart';
import 'report_scale.dart';

/// Günlük raporu tek bir uzun JPG olarak çizer.
///
/// İçerik arttıkça görselin yüksekliği uzar; satırlar kesilmez, yazılar
/// küçültülmez. Bellek için görsel yatay bantlar halinde çizilir: her bant
/// RGB tamponuna aktarılıp serbest bırakılır, JPG kodlama ayrı isolate'ta
/// yapılır.
class ReportRenderer {
  const ReportRenderer();

  /// Mantıksal sayfa genişliği; çıktı genişliği `_width * ölçek` pikseldir.
  static const double _width = 720;
  static const double _minHeight = 900;
  static const double _margin = 32;
  static const double _headerHeight = 132;
  static const double _footerHeight = 60;
  static const double _content = _width - 2 * _margin;

  /// Tek bandın piksel yüksekliği.
  static const int _bandPixels = 1024;

  Future<ReportImage> render(ReportData data) async {
    final blocks = _buildBlocks(data);
    try {
      final body = blocks.fold<double>(0, (sum, b) => sum + b.height);
      final logicalHeight = max(
        _minHeight,
        _headerHeight + body + _footerHeight,
      ).ceilToDouble();
      final scale = ReportScale.choose(_width, logicalHeight);
      final widthPx = (_width * scale).round();
      final heightPx = (logicalHeight * scale).round();

      final rgb = Uint8List(widthPx * heightPx * 3);
      for (var top = 0; top < heightPx; top += _bandPixels) {
        final bandHeight = min(_bandPixels, heightPx - top);
        await _paintBand(
          rgb: rgb,
          data: data,
          blocks: blocks,
          scale: scale,
          logicalHeight: logicalHeight,
          widthPx: widthPx,
          top: top,
          bandHeight: bandHeight,
        );
      }

      final jpg = await compute(
        encodeRgbJpg,
        RgbImageJob(TransferableTypedData.fromList([rgb]), widthPx, heightPx),
      );
      return ReportImage(jpg, widthPx, heightPx);
    } finally {
      for (final block in blocks) {
        block.dispose();
      }
    }
  }

  List<_Block> _buildBlocks(ReportData data) => [
    _Heading(_SectionLook.fault, 'Açık Arızalar', data.faults.length),
    if (data.faults.isEmpty) _Empty('Açık arıza yok.'),
    for (final fault in data.faults) _FaultRow(fault),
    _Heading(_SectionLook.done, 'Tamamlanan İşler', data.done.length),
    if (data.done.isEmpty) _Empty('Tamamlanan iş yok.'),
    for (final line in data.done) _JobRow(_SectionLook.done, line),
    _Heading(_SectionLook.pending, 'Bekleyen İşler', data.pending.length),
    if (data.pending.isEmpty) _Empty('Bekleyen iş yok.'),
    for (final line in data.pending) _JobRow(_SectionLook.pending, line),
  ];

  Future<void> _paintBand({
    required Uint8List rgb,
    required ReportData data,
    required List<_Block> blocks,
    required double scale,
    required double logicalHeight,
    required int widthPx,
    required int top,
    required int bandHeight,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      Rect.fromLTWH(0, 0, widthPx.toDouble(), bandHeight.toDouble()),
    );
    // Önce piksel cinsinden kaydır, sonra ölçekle: bantlar birbirine
    // pikseli pikseline oturur.
    canvas.translate(0, -top.toDouble());
    canvas.scale(scale);

    final visibleTop = top / scale - 2;
    final visibleBottom = (top + bandHeight) / scale + 2;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, _width, logicalHeight),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    if (visibleTop < _headerHeight) _paintHeader(canvas, data.day);

    var y = _headerHeight;
    for (final block in blocks) {
      if (y > visibleBottom) break;
      if (y + block.height >= visibleTop) block.paint(canvas, y);
      y += block.height;
    }

    if (visibleBottom > logicalHeight - _footerHeight) {
      final footer = _text(
        'Atölye Günlük',
        16,
        AppColors.textMuted,
        maxWidth: _content,
      );
      footer.paint(
        canvas,
        Offset((_width - footer.width) / 2, logicalHeight - 40),
      );
      footer.dispose();
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(widthPx, bandHeight);
    picture.dispose();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (bytes == null) throw StateError('Rapor görseli oluşturulamadı');
    BandAssembler.copyRgbaToRgb(
      bytes.buffer.asUint8List(),
      rgb,
      top * widthPx,
      widthPx * bandHeight,
    );
  }

  void _paintHeader(ui.Canvas canvas, String day) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, _width, 108),
      Paint()..color = AppColors.primary,
    );
    final title = _text(
      'ATÖLYE GÜNLÜK',
      34,
      const Color(0xFFFFFFFF),
      weight: FontWeight.w800,
      maxWidth: _content,
    );
    title.paint(canvas, const Offset(_margin, 18));
    title.dispose();
    final date = _text(
      'Günlük Rapor  ·  ${Day.formatLong(day)}',
      20,
      const Color(0xFFFFFFFF),
      maxWidth: _content,
    );
    date.paint(canvas, const Offset(_margin, 66));
    date.dispose();
  }
}

TextPainter _text(
  String value,
  double size,
  Color color, {
  FontWeight weight = FontWeight.w400,
  required double maxWidth,
  int? maxLines,
  String? ellipsis,
}) => TextPainter(
  text: TextSpan(
    text: value,
    style: TextStyle(
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: 1.3,
    ),
  ),
  textDirection: TextDirection.ltr,
  maxLines: maxLines,
  ellipsis: ellipsis,
)..layout(maxWidth: maxWidth);

/// Bölüm renkleri: kırmızı / yeşil / altın.
enum _SectionLook {
  fault(AppColors.fault, AppColors.faultDark, AppColors.faultSoft),
  done(AppColors.done, AppColors.doneDark, AppColors.doneSoft),
  pending(AppColors.pending, AppColors.pendingDark, AppColors.pendingSoft);

  const _SectionLook(this.color, this.dark, this.soft);

  final Color color;
  final Color dark;
  final Color soft;
}

sealed class _Block {
  double get height;

  void paint(ui.Canvas canvas, double y);

  void dispose();
}

class _Heading extends _Block {
  _Heading(this.look, this.title, this.count)
    : _title = _text(
        title,
        25,
        look.dark,
        weight: FontWeight.w700,
        maxWidth: ReportRenderer._content - 150,
      ),
      _count = _text(
        '$count',
        22,
        const Color(0xFFFFFFFF),
        weight: FontWeight.w800,
        maxWidth: 80,
      );

  final _SectionLook look;
  final String title;
  final int count;
  final TextPainter _title;
  final TextPainter _count;

  @override
  double get height => 68;

  @override
  void paint(ui.Canvas canvas, double y) {
    const left = ReportRenderer._margin;
    const right = ReportRenderer._width - ReportRenderer._margin;
    canvas.drawRRect(
      RRect.fromLTRBR(left, y + 14, right, y + 60, const Radius.circular(8)),
      Paint()..color = look.soft,
    );
    canvas.drawRect(
      Rect.fromLTWH(left, y + 14, 6, 46),
      Paint()..color = look.color,
    );
    _paintIcon(canvas, Offset(left + 36, y + 37), look);
    _title.paint(canvas, Offset(left + 60, y + 37 - _title.height / 2));

    // Sağda belirgin kayıt sayısı.
    final pillWidth = max(34.0, _count.width + 22);
    final pill = RRect.fromLTRBR(
      right - 12 - pillWidth,
      y + 22,
      right - 12,
      y + 52,
      const Radius.circular(15),
    );
    canvas.drawRRect(pill, Paint()..color = look.color);
    _count.paint(
      canvas,
      Offset(pill.left + (pillWidth - _count.width) / 2, y + 37 - _count.height / 2),
    );
  }

  /// Simgeler yazı tipine bağlı olmasın diye doğrudan çizilir.
  static void _paintIcon(ui.Canvas canvas, Offset c, _SectionLook look) {
    canvas.drawCircle(c, 15, Paint()..color = look.color);
    final stroke = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (look) {
      case _SectionLook.fault:
        // Ünlem
        canvas.drawLine(c.translate(0, -8), c.translate(0, 2), stroke);
        canvas.drawCircle(
          c.translate(0, 8),
          1.8,
          Paint()..color = const Color(0xFFFFFFFF),
        );
      case _SectionLook.done:
        // Onay işareti
        final path = Path()
          ..moveTo(c.dx - 7, c.dy)
          ..lineTo(c.dx - 2, c.dy + 6)
          ..lineTo(c.dx + 8, c.dy - 6);
        canvas.drawPath(path, stroke);
      case _SectionLook.pending:
        // Saat
        canvas.drawLine(c, c.translate(0, -8), stroke);
        canvas.drawLine(c, c.translate(6, 3), stroke);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _count.dispose();
  }
}

class _Empty extends _Block {
  _Empty(String message)
    : _painter = _text(
        message,
        20,
        AppColors.textMuted,
        maxWidth: ReportRenderer._content,
      );

  final TextPainter _painter;

  @override
  double get height => _painter.height + 28;

  @override
  void paint(ui.Canvas canvas, double y) =>
      _painter.paint(canvas, Offset(ReportRenderer._margin + 8, y + 12));

  @override
  void dispose() => _painter.dispose();
}

void _divider(ui.Canvas canvas, double y) => canvas.drawRect(
  Rect.fromLTWH(ReportRenderer._margin, y, ReportRenderer._content, 1),
    Paint()..color = AppColors.border,
);

void _bullet(ui.Canvas canvas, double x, double centerY, Color color) =>
    canvas.drawCircle(Offset(x, centerY), 4.5, Paint()..color = color);

/// Açık arıza satırı:
///
/// * Ekipman adı solda, büyük ve kalın.
/// * Konum · tarih · Crest bilgisi aynı satırda, başlığın sağında, küçük
///   puntoda ve aynı taban çizgisinde. Crest Var yeşil, Crest Yok kırmızı.
/// * Konum uzunsa "…" ile kısaltılır; tarih ve Crest her zaman görünür.
/// * Açıklama başlığın altında, tam genişlikte.
class _FaultRow extends _Block {
  _FaultRow(ReportFault fault) {
    const textLeft = ReportRenderer._margin + 8 + 20;
    const right = ReportRenderer._width - ReportRenderer._margin - 8;
    const available = right - textLeft;
    const gap = 16.0;
    const metaSize = 18.0;

    final separator = _text(
      '  ·  ',
      metaSize,
      AppColors.textMuted,
      maxWidth: 80,
    );
    final date = _text(
      fault.date,
      metaSize,
      AppColors.textMuted,
      maxWidth: 200,
    );
    final crest = fault.crest;
    final crestPainter = crest == null
        ? null
        : _text(
            crest.label,
            metaSize,
            crest == CrestStatus.present ? AppColors.done : AppColors.fault,
            weight: FontWeight.w800,
            maxWidth: 200,
          );

    final hasLocation = fault.location.isNotEmpty;
    const reservedLocation = 130.0;
    var fixed = date.width;
    if (crestPainter != null) fixed += separator.width + crestPainter.width;
    if (hasLocation) fixed += separator.width;

    // Başlık çok uzunsa kendi sütununda alt satıra geçer; konum için en az
    // [reservedLocation] genişlik ayrılır.
    final titleMax = max(
      120.0,
      available - gap - fixed - (hasLocation ? reservedLocation : 0),
    );
    _title = _text(
      fault.equipment,
      29,
      AppColors.textStrong,
      weight: FontWeight.w800,
      maxWidth: titleMax,
      maxLines: 3,
      ellipsis: '…',
    );

    TextPainter? location;
    if (hasLocation) {
      final locationMax = max(
        60.0,
        available - gap - fixed - _title.width,
      );
      location = _text(
        fault.location,
        metaSize,
        AppColors.textMuted,
        maxWidth: locationMax,
        maxLines: 1,
        ellipsis: '…',
      );
    }

    // Sağdan sola: Crest, ayraç, tarih, ayraç, konum.
    _meta = [
      if (location != null) ...[location, separator],
      date,
      if (crestPainter != null) ...[separator, crestPainter],
    ];
    _ownedSeparator = separator;

    _description = _text(
      fault.description,
      20,
      AppColors.textBody,
      maxWidth: available,
    );

    final titleBaseline = _title.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    var firstLine = _title.height;
    _offsets = [];
    for (final painter in _meta) {
      final offset = max(
        0.0,
        titleBaseline -
            painter.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      );
      _offsets.add(offset);
      firstLine = max(firstLine, offset + painter.height);
    }
    _firstLine = firstLine;
  }

  late final TextPainter _title;
  late final List<TextPainter> _meta;
  late final List<double> _offsets;
  late final TextPainter _ownedSeparator;
  late final TextPainter _description;
  late final double _firstLine;

  @override
  double get height => 12 + _firstLine + 4 + _description.height + 13;

  @override
  void paint(ui.Canvas canvas, double y) {
    const textLeft = ReportRenderer._margin + 8 + 20;
    const right = ReportRenderer._width - ReportRenderer._margin - 8;
    _bullet(canvas, ReportRenderer._margin + 14, y + 12 + 18, AppColors.fault);
    _title.paint(canvas, Offset(textLeft, y + 12));

    var x = right;
    for (var i = _meta.length - 1; i >= 0; i--) {
      final painter = _meta[i];
      x -= painter.width;
      painter.paint(canvas, Offset(x, y + 12 + _offsets[i]));
    }
    _description.paint(canvas, Offset(textLeft, y + 12 + _firstLine + 4));
    _divider(canvas, y + height - 1);
  }

  @override
  void dispose() {
    _title.dispose();
    for (final painter in _meta) {
      // Ayraç birden çok kez listede bulunur; bir kez bırakılır.
      if (!identical(painter, _ownedSeparator)) painter.dispose();
    }
    _ownedSeparator.dispose();
    _description.dispose();
  }
}

class _JobRow extends _Block {
  _JobRow(this.look, String description)
    : _description = _text(
        description,
        21,
        AppColors.textBody,
        maxWidth: ReportRenderer._content - 48,
      );

  final _SectionLook look;
  final TextPainter _description;

  @override
  double get height => _description.height + 25;

  @override
  void paint(ui.Canvas canvas, double y) {
    _bullet(canvas, ReportRenderer._margin + 14, y + 12 + 14, look.color);
    _description.paint(canvas, Offset(ReportRenderer._margin + 36, y + 12));
    _divider(canvas, y + height - 1);
  }

  @override
  void dispose() => _description.dispose();
}
