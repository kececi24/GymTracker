import 'package:flutter/foundation.dart';

import '../../domain/shared_programs.dart';

/// Shows and changes whether one of the caller's programs is public.
///
/// Program responses do not include publication state, so the public copy is
/// read back after every change instead of trusting the request outcome.
class ProgramPublicationController extends ChangeNotifier {
  ProgramPublicationController(this._repository, this.programId);

  final SharedProgramRepository _repository;
  final String programId;
  SharedProgram? _current;
  SharedProgram? _published;
  bool _loading = false;
  bool _loadFailed = false;
  bool _saving = false;
  String? _error;
  bool _disposed = false;

  /// The latest saved version of the program.
  SharedProgram? get current => _current;

  /// The version other people can see, or `null` when the program is private.
  SharedProgram? get published => _published;
  bool get isPublished => _published != null;
  bool get loading => _loading;
  bool get loadFailed => _loadFailed;
  bool get saving => _saving;
  String? get error => _error;

  bool get hasPrivateEdits {
    final current = _current;
    final published = _published;
    return current != null &&
        published != null &&
        !published.hasSameContent(current);
  }

  Future<void> load() async {
    if (_disposed || _loading || _saving) return;
    _loading = true;
    _error = null;
    notifyListeners();
    await _readStatus();
    if (_disposed) return;
    _loading = false;
    notifyListeners();
  }

  Future<void> publish() => _change(
    () => _repository.setPublished(programId, published: true),
    applied: () => isPublished,
  );

  Future<void> unpublish() => _change(
    () => _repository.setPublished(programId, published: false),
    applied: () => !isPublished,
  );

  /// Replaces the public version with the latest saved one.
  ///
  /// Publishing keeps the version that is already public, so the old one has
  /// to be unpublished first.
  Future<void> republish() => _change(
    () async {
      await _repository.setPublished(programId, published: false);
      await _repository.setPublished(programId, published: true);
    },
    applied: () => isPublished && !hasPrivateEdits,
    failure: () => isPublished
        ? null
        : 'The old public version was removed, but the new one was not '
              'published. Your plan is private for now.',
  );

  Future<void> _change(
    Future<void> Function() request, {
    required bool Function() applied,
    String? Function()? failure,
  }) async {
    if (_disposed || _saving || _loading) return;
    _saving = true;
    _error = null;
    notifyListeners();
    String? reason;
    try {
      await request();
    } on SharedProgramRejected catch (error) {
      reason = error.message;
    } on SharedProgramUnavailable {
      reason = 'This program is no longer available.';
    } catch (_) {
      reason = 'Check your connection and try again.';
    }
    if (_disposed) return;
    await _readStatus();
    if (_disposed) return;
    // A request can reach the server even when its response is lost.
    if (!_loadFailed && !applied()) {
      _error = [
        failure?.call() ?? 'Could not update sharing.',
        ?reason,
      ].join(' ');
    }
    _saving = false;
    notifyListeners();
  }

  Future<void> _readStatus() async {
    try {
      final (current, published) = await (
        _repository.ownedProgram(programId),
        _publishedOrNull(),
      ).wait;
      _current = current;
      _published = published;
      _loadFailed = false;
    } catch (_) {
      _loadFailed = true;
    }
  }

  Future<SharedProgram?> _publishedOrNull() async {
    try {
      return await _repository.publishedProgram(programId);
    } on SharedProgramUnavailable {
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
