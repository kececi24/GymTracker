import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// User-scoped local cache for in-progress onboarding steps so backgrounding
/// or closing the app resumes from the exact step and inputs.
/// Cleared automatically on completion and on sign-out (NFR-02).
class OnboardingDraftStore {
  OnboardingDraftStore({
    Future<String?> Function(String key)? readRaw,
    Future<void> Function(String key, String value)? writeRaw,
    Future<void> Function(String key)? deleteRaw,
  }) : _readRaw = readRaw ?? _defaultRead,
       _writeRaw = writeRaw ?? _defaultWrite,
       _deleteRaw = deleteRaw ?? _defaultDelete;

  final Future<String?> Function(String key) _readRaw;
  final Future<void> Function(String key, String value) _writeRaw;
  final Future<void> Function(String key) _deleteRaw;

  static final Map<String, String> _memoryFallback = <String, String>{};

  static String _keyForUid(String uid) {
    final cleaned = uid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return 'onboarding_draft_${cleaned.isEmpty ? 'anonymous' : cleaned}.json';
  }

  Future<Map<String, dynamic>?> load(String uid) async {
    if (uid.trim().isEmpty) return null;
    final key = _keyForUid(uid);
    try {
      final raw = await _readRaw(key);
      if (raw == null || raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      // Corrupt or unreadable draft falls back cleanly to fresh onboarding.
    }
    return null;
  }

  Future<void> save(String uid, Map<String, dynamic> draft) async {
    if (uid.trim().isEmpty) return;
    final key = _keyForUid(uid);
    try {
      final encoded = jsonEncode(draft);
      await _writeRaw(key, encoded);
    } catch (_) {
      // Never block onboarding UI if disk storage is unavailable.
    }
  }

  Future<void> clear(String uid) async {
    if (uid.trim().isEmpty) return;
    final key = _keyForUid(uid);
    try {
      await _deleteRaw(key);
    } catch (_) {
      // Best-effort cleanup.
    }
  }

  static Future<String?> _defaultRead(String key) async {
    if (kIsWeb) return _memoryFallback[key];
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$key');
      if (!await file.exists()) return _memoryFallback[key];
      return await file.readAsString();
    } catch (_) {
      return _memoryFallback[key];
    }
  }

  static Future<void> _defaultWrite(String key, String value) async {
    _memoryFallback[key] = value;
    if (kIsWeb) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$key');
      await file.writeAsString(value, flush: true);
    } catch (_) {
      // Memory fallback already updated.
    }
  }

  static Future<void> _defaultDelete(String key) async {
    _memoryFallback.remove(key);
    if (kIsWeb) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$key');
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cleanup errors.
    }
  }
}

final onboardingDraftStoreProvider = Provider<OnboardingDraftStore>(
  (ref) => OnboardingDraftStore(),
);
