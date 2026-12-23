import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Compresses picked profile images into WebP on Android via the native
/// `Bitmap.compress(WEBP_LOSSY)` channel (`com.gymtracker.app/image_encoder`).
/// Falls back to original bytes on non-Android platforms or widget tests.
class AvatarWebpEncoder {
  static const MethodChannel _channel = MethodChannel(
    'com.gymtracker.app/image_encoder',
  );

  static Future<Uint8List> compressToWebp(
    Uint8List inputBytes, {
    int maxDimension = 512,
    int quality = 78,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return inputBytes;
    }
    try {
      final compressed = await _channel.invokeMethod<Uint8List>(
        'compressToWebp',
        {'bytes': inputBytes, 'maxDimension': maxDimension, 'quality': quality},
      );
      if (compressed != null && compressed.isNotEmpty) {
        return compressed;
      }
    } on MissingPluginException {
      // Fall back gracefully in unit/widget tests or unsupported hosts.
    } on PlatformException {
      // Fall back to original picked bytes if native WebP encode fails.
    }
    return inputBytes;
  }
}
