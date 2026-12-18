import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../application/coach_purpose.dart';

/// Owner-scoped local device cache mapping each [CoachPurpose] to its server
/// conversation ID for fast reopening. The server remains authoritative on
/// launch or after app reinstall.
class CoachConversationLinkStore {
  CoachConversationLinkStore._({required this._inMemoryOnly});

  factory CoachConversationLinkStore() =>
      CoachConversationLinkStore._(inMemoryOnly: false);

  factory CoachConversationLinkStore.inMemory() =>
      CoachConversationLinkStore._(inMemoryOnly: true);

  final bool _inMemoryOnly;
  final Map<String, Map<String, String>> _memory = {};

  Future<File?> _file() async {
    if (_inMemoryOnly || kIsWeb) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File('${dir.path}${Platform.pathSeparator}coach_links_v1.json');
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, Map<String, String>>> _readAll() async {
    final file = await _file();
    if (file == null) {
      return {
        for (final entry in _memory.entries)
          entry.key: Map<String, String>.from(entry.value),
      };
    }
    try {
      if (!await file.exists()) return {};
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return {};
      final result = <String, Map<String, String>>{};
      for (final entry in decoded.entries) {
        if (entry.key is String && entry.value is Map) {
          result[entry.key as String] = {
            for (final inner in (entry.value as Map).entries)
              if (inner.key is String && inner.value is String)
                inner.key as String: inner.value as String,
          };
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeAll(Map<String, Map<String, String>> data) async {
    final file = await _file();
    if (file == null) {
      _memory
        ..clear()
        ..addAll({
          for (final entry in data.entries)
            entry.key: Map<String, String>.from(entry.value),
        });
      return;
    }
    try {
      await file.writeAsString(jsonEncode(data), flush: true);
    } catch (_) {
      // Cache persistence is best-effort; server remains authoritative.
    }
  }

  Future<Map<CoachPurpose, String>> readForOwner(String ownerUid) async {
    if (ownerUid.isEmpty) return {};
    final all = await _readAll();
    final raw = all[ownerUid];
    if (raw == null) return {};
    final map = <CoachPurpose, String>{};
    for (final entry in raw.entries) {
      final purpose = CoachPurpose.tryParse(entry.key);
      if (purpose != null && entry.value.isNotEmpty) {
        map[purpose] = entry.value;
      }
    }
    return map;
  }

  Future<String?> readLink(String ownerUid, CoachPurpose purpose) async {
    final links = await readForOwner(ownerUid);
    return links[purpose];
  }

  Future<void> writeLink(
    String ownerUid,
    CoachPurpose purpose,
    String conversationId,
  ) async {
    if (ownerUid.isEmpty || conversationId.isEmpty) return;
    final all = await _readAll();
    final ownerMap = Map<String, String>.from(all[ownerUid] ?? const {});
    ownerMap[purpose.apiValue] = conversationId;
    all[ownerUid] = ownerMap;
    await _writeAll(all);
  }

  Future<void> replaceOwnerLinks(
    String ownerUid,
    Map<CoachPurpose, String> serverLinks,
  ) async {
    if (ownerUid.isEmpty) return;
    final all = await _readAll();
    all[ownerUid] = {
      for (final entry in serverLinks.entries) entry.key.apiValue: entry.value,
    };
    await _writeAll(all);
  }

  Future<void> clearAccountData(String ownerUid) async {
    if (ownerUid.isEmpty) return;
    final all = await _readAll();
    if (all.remove(ownerUid) != null) {
      await _writeAll(all);
    }
  }
}
