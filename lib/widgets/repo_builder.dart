import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/records_repository.dart';
import 'app_scope.dart';

/// Veri değiştikçe [load] sonucunu yeniden okuyup ekranı günceller.
class RepoBuilder<T> extends StatefulWidget {
  const RepoBuilder({super.key, required this.load, required this.builder});

  final Future<T> Function(RecordsRepository repository) load;
  final Widget Function(BuildContext context, T data) builder;

  @override
  State<RepoBuilder<T>> createState() => _RepoBuilderState<T>();
}

class _RepoBuilderState<T> extends State<RepoBuilder<T>> {
  StreamSubscription<void>? _subscription;
  late RecordsRepository _repository;
  T? _data;
  Object? _error;
  int _request = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_subscription != null) return;
    _repository = AppScope.of(context).repository;
    _subscription = _repository.changes.listen((_) => _reload());
    _reload();
  }

  Future<void> _reload() async {
    final request = ++_request;
    try {
      final data = await widget.load(_repository);
      if (!mounted || request != _request) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() => _error = error);
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Kayıtlar okunamadı:\n$_error'),
        ),
      );
    }
    final data = _data;
    if (data == null) return const Center(child: CircularProgressIndicator());
    return widget.builder(context, data);
  }
}
