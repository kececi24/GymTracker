import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:dio/dio.dart';

import 'progress_repository.dart';

class TransformationPhoto {
  const TransformationPhoto({
    required this.date,
    required this.weight,
    required this.fat,
    required this.score,
    this.imageData,
    this.isSaved = false,
  });

  factory TransformationPhoto.empty() =>
      TransformationPhoto(date: DateTime.now(), weight: 0, fat: 0, score: 0);

  final DateTime date;
  final double weight;
  final double fat;
  final int score;
  final String? imageData;
  final bool isSaved;

  TransformationPhoto copyWith({
    DateTime? date,
    double? weight,
    double? fat,
    int? score,
    String? imageData,
  }) => TransformationPhoto(
    date: date ?? this.date,
    weight: weight ?? this.weight,
    fat: fat ?? this.fat,
    score: score ?? this.score,
    imageData: imageData ?? this.imageData,
    isSaved: true,
  );

  Map<String, dynamic> toJson() => {
    'takenAtUtc': date.toUtc().toIso8601String(),
    'weightKg': weight == 0 ? null : weight,
    'fatPercent': fat == 0 ? null : fat,
    'score': score,
    'imageData': imageData,
  };

  factory TransformationPhoto.fromJson(Map<String, dynamic> json) =>
      TransformationPhoto(
        date:
            DateTime.tryParse(json['takenAtUtc'] as String? ?? '') ??
            DateTime.now(),
        weight: (json['weightKg'] as num?)?.toDouble() ?? 0,
        fat: (json['fatPercent'] as num?)?.toDouble() ?? 0,
        score: (json['score'] as num?)?.toInt() ?? 0,
        imageData: json['imageData'] as String?,
        isSaved: true,
      );
}

class TransformationStore {
  final _repository = ProgressRepository(
    Dio(BaseOptions(baseUrl: const String.fromEnvironment('API_BASE_URL'))),
  );

  Future<Map<String, List<TransformationPhoto>>> load() async {
    final rows = await _repository.loadPhotos();
    final result = <String, List<TransformationPhoto>>{};
    for (final row in rows) {
      final pose = row['pose'] as String;
      final slot = row['slot'] as int;
      result.putIfAbsent(
        pose,
        () => [TransformationPhoto.empty(), TransformationPhoto.empty()],
      );
      result[pose]![slot] = TransformationPhoto.fromJson(row);
    }
    return result;
  }

  Future<void> savePhoto(String pose, int slot, TransformationPhoto photo) =>
      _repository.savePhoto(pose, slot, photo.toJson());

  Future<String> keepImage(XFile image) async {
    final bytes = await image.readAsBytes();
    if (bytes.isEmpty || bytes.length > 1000000) {
      throw StateError('Choose an image under 1 MB.');
    }
    return base64Encode(bytes);
  }
}
