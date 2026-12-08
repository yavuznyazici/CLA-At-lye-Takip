import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/day.dart';
import '../core/validators.dart';
import '../models/record.dart';
import '../theme/app_colors.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/photo_widgets.dart';

/// Arıza, iş ve not için ortak ekleme / düzenleme formu.
class RecordFormScreen extends StatefulWidget {
  const RecordFormScreen({
    super.key,
    required this.kind,
    this.existing,
    this.completed = false,
  });

  final RecordKind kind;

  /// Doluysa bu kayıt güncellenir; yeni kayıt oluşturulmaz (kimlik korunur).
  final Record? existing;

  /// Yeni iş doğrudan "tamamlanan" olarak eklenecekse `true`.
  final bool completed;

  @override
  State<RecordFormScreen> createState() => _RecordFormScreenState();
}

class _RecordFormScreenState extends State<RecordFormScreen> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _location;
  final ScrollController _scroll = ScrollController();
  String? _date;
  CrestStatus? _crest;

  /// Galeriden/kameradan yeni seçilen, henüz uygulama klasörüne
  /// kopyalanmamış fotoğraf.
  String? _pickedPath;
  String? _storedPhoto;

  bool _showErrors = false;
  bool _saving = false;
  bool _dirty = false;

  bool get _isFault => widget.kind == RecordKind.fault;
  bool get _isNote => widget.kind == RecordKind.note;
  bool get _isNewCompletedJob => widget.completed && widget.existing == null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _title = TextEditingController(text: existing?.title);
    _description = TextEditingController(text: existing?.description);
    _location = TextEditingController(text: existing?.location);
    _date = existing?.recordDate;
    _crest = existing?.crest;
    _storedPhoto = existing?.photo;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String? get _equipmentError =>
      _isFault ? Validators.equipment(_title.text) : null;

  String? get _descriptionError => switch (widget.kind) {
    RecordKind.fault => Validators.faultDescription(_description.text),
    RecordKind.task => Validators.jobDescription(_description.text),
    RecordKind.note => Validators.noteDescription(_description.text),
  };

  String? get _locationError =>
      _isFault ? Validators.location(_location.text) : null;

  String? get _crestError => _isFault ? Validators.crest(_crest) : null;

  List<String> get _errors => [
    ?_equipmentError,
    ?_descriptionError,
    ?_locationError,
    ?_crestError,
  ];

  String get _heading {
    final editing = widget.existing != null;
    return switch (widget.kind) {
      RecordKind.fault => editing ? 'Arızayı Düzenle' : 'Yeni Açık Arıza',
      RecordKind.task =>
        editing
            ? 'İşi Düzenle'
            : widget.completed
            ? 'Yeni Tamamlanan İş'
            : 'Yeni Bekleyen İş',
      RecordKind.note => editing ? 'Notu Düzenle' : 'Yeni Kişisel Not',
    };
  }

  void _changed() => setState(() => _dirty = true);

  Future<void> _pickDate(String today) async {
    final last = Day.parse(today);
    final initial = Day.parse(_date ?? today);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(last) ? last : initial,
      firstDate: DateTime(2000),
      lastDate: last,
    );
    if (picked == null) return;
    _date = Day.key(picked);
    _changed();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_errors.isNotEmpty) {
      setState(() => _showErrors = true);
      FocusScope.of(context).unfocus();
      if (_scroll.hasClients) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    setState(() => _saving = true);

    final scope = AppScope.of(context);
    final repository = scope.repository;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    String? imported;
    try {
      final picked = _pickedPath;
      if (picked != null) imported = await scope.photos.import(picked);
      final photo = imported ?? _storedPhoto;
      final existing = widget.existing;

      if (existing != null) {
        await repository.update(
          existing.id,
          title: _title.text,
          description: _description.text,
          location: _location.text,
          crest: _crest,
          recordDate: _date,
          photo: photo,
        );
        final old = existing.photo;
        if (old != null &&
            old != photo &&
            !await repository.isPhotoReferenced(old)) {
          await scope.photos.delete(old);
        }
      } else {
        switch (widget.kind) {
          case RecordKind.fault:
            await repository.addFault(
              equipment: _title.text,
              description: _description.text,
              location: _location.text,
              crest: _crest,
              recordDate: _date,
              photo: photo,
            );
          case RecordKind.task:
            if (widget.completed) {
              await repository.addCompletedJob(
                _description.text,
                completedDate: _date,
              );
            } else {
              await repository.addPendingJob(_description.text);
            }
          case RecordKind.note:
            await repository.addNote(
              title: _title.text,
              description: _description.text,
              photo: photo,
            );
        }
      }
      _dirty = false;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            existing != null ? 'Kayıt güncellendi' : 'Kayıt eklendi',
          ),
        ),
      );
      navigator.pop();
    } catch (error) {
      if (imported != null && !await repository.isPhotoReferenced(imported)) {
        await scope.photos.delete(imported);
      }
      messenger.showSnackBar(SnackBar(content: Text('Kaydedilemedi: $error')));
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDiscard() async {
    final navigator = Navigator.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Değişiklikler kaydedilmedi'),
        content: const Text('Kaydetmeden çıkmak istiyor musunuz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Forma dön'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Çık'),
          ),
        ],
      ),
    );
    if (discard ?? false) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final today = scope.repository.today;
    final errors = _showErrors ? _errors : const <String>[];
    final stored = _storedPhoto;
    final picked = _pickedPath;
    final photoFile = picked != null
        ? File(picked)
        : stored != null
        ? scope.photos.file(stored)
        : null;

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_heading)),
        bottomNavigationBar: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Material(
            color: AppColors.surface,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Kaydediliyor…' : 'Kaydet'),
                ),
              ),
            ),
          ),
        ),
        body: ListView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          children: [
            if (errors.isNotEmpty) ValidationBanner(errors),
            if (_isFault) ...[
              TextField(
                controller: _title,
                autofocus: widget.existing == null,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  labelText: 'Ekipman bilgisi / kodu *',
                  hintText: Validators.equipmentHint,
                  errorText: _showErrors ? _equipmentError : null,
                ),
                onChanged: (_) => _changed(),
              ),
              const SizedBox(height: 14),
            ],
            if (_isNote) ...[
              TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Not başlığı (isteğe bağlı)',
                ),
                onChanged: (_) => _changed(),
              ),
              const SizedBox(height: 14),
            ],
            TextField(
              controller: _description,
              autofocus: !_isFault && !_isNote && widget.existing == null,
              textCapitalization: TextCapitalization.sentences,
              keyboardType: TextInputType.multiline,
              minLines: 3,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: switch (widget.kind) {
                  RecordKind.fault => 'Açıklama *',
                  RecordKind.task => 'İş açıklaması *',
                  RecordKind.note => 'Not açıklaması *',
                },
                alignLabelWithHint: true,
                errorText: _showErrors ? _descriptionError : null,
              ),
              onChanged: (_) => _changed(),
            ),
            if (_isFault) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _location,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Konum / park yeri *',
                  errorText: _showErrors ? _locationError : null,
                ),
                onChanged: (_) => _changed(),
              ),
            ],
            if (_isFault || _isNewCompletedJob) ...[
              const SizedBox(height: 14),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _pickDate(today),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: _isFault
                        ? 'Oluşturulma tarihi'
                        : 'Tamamlanma tarihi',
                    suffixIcon: const Icon(Icons.calendar_today_outlined),
                  ),
                  child: Text(Day.format(_date ?? today)),
                ),
              ),
            ],
            if (_isFault) ...[
              const SizedBox(height: 18),
              _CrestSelector(
                value: _crest,
                error: _showErrors ? _crestError : null,
                onChanged: (value) {
                  _crest = value;
                  _changed();
                },
              ),
            ],
            if (_isFault || _isNote) ...[
              const SizedBox(height: 18),
              PhotoField(
                file: photoFile,
                onPicked: (path) {
                  _pickedPath = path;
                  _changed();
                },
                onRemoved: () {
                  _pickedPath = null;
                  _storedPhoto = null;
                  _changed();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Crest Var" / "Crest Yok" radyo seçimi. Başlangıçta hiçbiri seçili değildir;
/// seçim yapılmadan kayıt kaydedilemez.
class _CrestSelector extends StatelessWidget {
  const _CrestSelector({
    required this.value,
    required this.error,
    required this.onChanged,
  });

  final CrestStatus? value;
  final String? error;
  final ValueChanged<CrestStatus> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Crest bilgisi *',
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
      const SizedBox(height: 8),
      RadioGroup<CrestStatus>(
        groupValue: value,
        onChanged: (selected) {
          if (selected != null) onChanged(selected);
        },
        child: Row(
          children: [
            for (final status in CrestStatus.values) ...[
              if (status != CrestStatus.values.first)
                const SizedBox(width: 10),
              Expanded(child: _CrestTile(status, selected: value == status)),
            ],
          ],
        ),
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            error!,
            style: const TextStyle(
              color: AppColors.error,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
    ],
  );
}

class _CrestTile extends StatelessWidget {
  const _CrestTile(this.status, {required this.selected});

  final CrestStatus status;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = crestColor(status);
    return Material(
      color: selected ? color.withValues(alpha: 0.10) : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? color : AppColors.border,
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            RadioGroup.maybeOf<CrestStatus>(context)?.onChanged(status),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Radio<CrestStatus>(value: status),
                Expanded(
                  child: Text(
                    status.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: selected ? color : AppColors.textStrong,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
