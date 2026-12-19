import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/transformation_photo.dart';
import 'progress_auth.dart';

final transformationPhotoRepositoryProvider =
    Provider<TransformationPhotoRepository>(
      (ref) => ApiTransformationPhotoRepository(ref.watch(apiClientProvider)),
    );

class ApiTransformationPhotoRepository
    implements TransformationPhotoRepository {
  ApiTransformationPhotoRepository(this._client);

  final Dio _client;
  final _writes =
      <({String uid, TransformationPhotoSlot slot}), Future<void>>{};

  @override
  Future<Map<TransformationPhotoSlot, TransformationPhoto>> load() async {
    final response = await _client.get<List<dynamic>>(
      '/api/progress/photos',
      options: await progressAuthOptions(),
    );
    return {
      for (final row in response.data!.cast<Map<String, dynamic>>())
        (pose: row['pose'] as String, index: row['slot'] as int): _fromJson(
          row,
        ),
    };
  }

  @override
  Future<void> save(
    TransformationPhotoSlot slot,
    TransformationPhoto photo,
  ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Sign in to view progress.');
    final key = (uid: uid, slot: slot);
    final write = _writeAfter(_writes[key], uid, slot, photo);
    _writes[key] = write;
    try {
      await write;
    } finally {
      if (identical(_writes[key], write)) _writes.remove(key);
    }
  }

  Future<void> _writeAfter(
    Future<void>? previous,
    String uid,
    TransformationPhotoSlot slot,
    TransformationPhoto photo,
  ) async {
    await previous?.catchError((Object _) {});
    final bytes = photo.imageBytes;
    await _client.put<void>(
      '/api/progress/photos/${Uri.encodeComponent(slot.pose)}/${slot.index}',
      options: await progressAuthOptions(expectedUid: uid),
      data: {
        'takenAtUtc': photo.date.toUtc().toIso8601String(),
        'weightKg': photo.weight == 0 ? null : photo.weight,
        'fatPercent': photo.fat == 0 ? null : photo.fat,
        'score': photo.score,
        'imageData': bytes == null ? null : base64Encode(bytes),
      },
    );
  }

  TransformationPhoto _fromJson(Map<String, dynamic> json) {
    final imageData = json['imageData'] as String?;
    return TransformationPhoto(
      date:
          DateTime.tryParse(json['takenAtUtc'] as String? ?? '') ??
          DateTime.now(),
      weight: (json['weightKg'] as num?)?.toDouble() ?? 0,
      fat: (json['fatPercent'] as num?)?.toDouble() ?? 0,
      score: (json['score'] as num?)?.toInt() ?? 0,
      imageBytes: imageData == null ? null : base64Decode(imageData),
      isSaved: true,
    );
  }
}
