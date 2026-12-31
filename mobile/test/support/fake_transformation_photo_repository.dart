import 'package:gymtracker/features/progress/domain/transformation_photo.dart';

class FakeTransformationPhotoRepository
    implements TransformationPhotoRepository {
  FakeTransformationPhotoRepository([
    Map<TransformationPhotoSlot, TransformationPhoto>? initial,
  ]) : store = Map.of(initial ?? const {});

  final Map<TransformationPhotoSlot, TransformationPhoto> store;
  final writes = <(TransformationPhotoSlot, TransformationPhoto)>[];

  @override
  Future<Map<TransformationPhotoSlot, TransformationPhoto>> load() async =>
      Map.of(store);

  @override
  Future<void> save(
    TransformationPhotoSlot slot,
    TransformationPhoto photo,
  ) async {
    store[slot] = photo;
    writes.add((slot, photo));
  }
}
