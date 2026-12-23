import 'package:flutter/foundation.dart';

import '../../domain/shared_programs.dart';

/// Pages through the public plan catalogue.
class SharedProgramsController extends ChangeNotifier {
  SharedProgramsController(this._repository);

  final SharedProgramRepository _repository;
  List<SharedProgramSummary> _items = const [];
  String? _nextCursor;
  bool _loading = false;
  bool _loadFailed = false;
  bool _loadingMore = false;
  bool _loadMoreFailed = false;
  int _generation = 0;
  bool _disposed = false;

  List<SharedProgramSummary> get items => _items;
  bool get hasMore => _nextCursor != null;
  bool get loading => _loading;
  bool get loadFailed => _loadFailed;
  bool get loadingMore => _loadingMore;
  bool get loadMoreFailed => _loadMoreFailed;

  Future<void> refresh() async {
    final generation = ++_generation;
    _loading = true;
    _loadFailed = false;
    _loadingMore = false;
    _loadMoreFailed = false;
    notifyListeners();
    try {
      final page = await _repository.browse();
      if (!_isCurrent(generation)) return;
      _items = List.unmodifiable(page.items);
      _nextCursor = page.nextCursor;
    } catch (_) {
      if (_isCurrent(generation)) _loadFailed = true;
    } finally {
      if (_isCurrent(generation)) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    final cursor = _nextCursor;
    if (cursor == null || _loading || _loadingMore) return;
    final generation = _generation;
    _loadingMore = true;
    _loadMoreFailed = false;
    notifyListeners();
    try {
      final page = await _repository.browse(afterId: cursor);
      if (!_isCurrent(generation)) return;
      _items = List.unmodifiable([..._items, ...page.items]);
      _nextCursor = page.nextCursor;
    } catch (_) {
      if (_isCurrent(generation)) _loadMoreFailed = true;
    } finally {
      if (_isCurrent(generation)) {
        _loadingMore = false;
        notifyListeners();
      }
    }
  }

  /// Drops a plan that turned out to be unpublished since it was listed.
  void remove(String programId) {
    if (_disposed) return;
    _items = List.unmodifiable(_items.where((item) => item.id != programId));
    notifyListeners();
  }

  bool _isCurrent(int generation) => !_disposed && generation == _generation;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
