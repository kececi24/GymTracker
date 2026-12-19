import 'dart:typed_data';

typedef TransformationPhotoSlot = ({String pose, int index});

class TransformationPhoto {
  const TransformationPhoto({
    required this.date,
    required this.weight,
    required this.fat,
    required this.score,
    this.imageBytes,
    this.isSaved = false,
  });

  factory TransformationPhoto.empty() =>
      TransformationPhoto(date: DateTime.now(), weight: 0, fat: 0, score: 0);

  final DateTime date;
  final double weight;
  final double fat;
  final int score;
  final Uint8List? imageBytes;
  final bool isSaved;

  TransformationPhoto copyWith({
    DateTime? date,
    double? weight,
    double? fat,
    int? score,
    Uint8List? imageBytes,
  }) => TransformationPhoto(
    date: date ?? this.date,
    weight: weight ?? this.weight,
    fat: fat ?? this.fat,
    score: score ?? this.score,
    imageBytes: imageBytes ?? this.imageBytes,
    isSaved: true,
  );
}

abstract interface class TransformationPhotoRepository {
  Future<Map<TransformationPhotoSlot, TransformationPhoto>> load();

  Future<void> save(TransformationPhotoSlot slot, TransformationPhoto photo);
}
