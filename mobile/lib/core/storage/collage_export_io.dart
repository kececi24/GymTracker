import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<String> saveCollage(Uint8List bytes) async {
  final dir = await getApplicationDocumentsDirectory();
  final path =
      '${dir.path}${Platform.pathSeparator}gymtracker-transformation.png';
  await File(path).writeAsBytes(bytes);
  return 'Comparison collage saved to $path';
}

Future<void> deleteSavedCollage() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(
      '${dir.path}${Platform.pathSeparator}gymtracker-transformation.png',
    );
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {
    // Best-effort cleanup when directory or file is unavailable.
  }
}
