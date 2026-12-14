import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Persists the most recent password-reset cooldown deadline so route disposal
/// and app restarts cannot reset the countdown shown to the user.
/// Mirrors Unible's PasswordResetCooldownStore without adding extra pub deps.
class PasswordResetCooldownStore {
  PasswordResetCooldownStore({
    Future<String?> Function()? readRaw,
    Future<void> Function(String value)? writeRaw,
    Future<void> Function()? deleteRaw,
  }) : _readRaw = readRaw ?? _defaultRead,
       _writeRaw = writeRaw ?? _defaultWrite,
       _deleteRaw = deleteRaw ?? _defaultDelete;

  factory PasswordResetCooldownStore.inMemory() {
    String? raw;
    return PasswordResetCooldownStore(
      readRaw: () async => raw,
      writeRaw: (value) async {
        raw = value;
      },
      deleteRaw: () async {
        raw = null;
      },
    );
  }

  static const _fileName = 'auth_password_reset_cooldown.json';
  static String? _memoryFallback;

  final Future<String?> Function() _readRaw;
  final Future<void> Function(String value) _writeRaw;
  final Future<void> Function() _deleteRaw;

  String? _lastEmail;
  int? _deadlineMs;
  bool _hydrated = false;

  String? get lastEmail {
    final value = _lastEmail?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  DateTime? deadlineFor(String email) {
    final normalized = email.trim().toLowerCase();
    if (_lastEmail != normalized || _deadlineMs == null) {
      return null;
    }
    return DateTime.fromMillisecondsSinceEpoch(_deadlineMs!);
  }

  Future<void> hydrate() async {
    if (_hydrated) {
      return;
    }
    _hydrated = true;
    try {
      final raw = await _readRaw();
      if (raw == null || raw.trim().isEmpty) {
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return;
      }
      final storedEmail = decoded['email'];
      final storedDeadline = decoded['nextAllowedAtMs'];
      if (storedEmail is String && storedEmail.trim().isNotEmpty) {
        _lastEmail = storedEmail.trim().toLowerCase();
      }
      if (storedDeadline is num) {
        _deadlineMs = storedDeadline.toInt();
      }
    } catch (_) {
      // Corrupt or unreadable cooldown cache falls back cleanly.
    }
  }

  Future<void> save(String email, DateTime nextAllowedAt) async {
    final normalized = email.trim().toLowerCase();
    _lastEmail = normalized;
    _deadlineMs = nextAllowedAt.millisecondsSinceEpoch;
    _hydrated = true;
    try {
      await _writeRaw(
        jsonEncode({'email': normalized, 'nextAllowedAtMs': _deadlineMs}),
      );
    } catch (_) {
      // In-memory state is already updated.
    }
  }

  Future<void> clear() async {
    _lastEmail = null;
    _deadlineMs = null;
    _hydrated = true;
    _memoryFallback = null;
    try {
      await _deleteRaw();
    } catch (_) {
      // Best-effort local cleanup.
    }
  }

  static Future<String?> _defaultRead() async {
    if (kIsWeb) {
      return _memoryFallback;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      if (!await file.exists()) {
        return _memoryFallback;
      }
      return await file.readAsString();
    } catch (_) {
      return _memoryFallback;
    }
  }

  static Future<void> _defaultWrite(String value) async {
    _memoryFallback = value;
    if (kIsWeb) {
      return;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      await file.writeAsString(value, flush: true);
    } catch (_) {
      // Memory fallback already updated.
    }
  }

  static Future<void> _defaultDelete() async {
    _memoryFallback = null;
    if (kIsWeb) {
      return;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Best-effort cleanup.
    }
  }
}

final passwordResetCooldownStoreProvider = Provider<PasswordResetCooldownStore>(
  (ref) => PasswordResetCooldownStore(),
);
