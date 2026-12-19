import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'device_timezone_android.dart'
    if (dart.library.js_interop) 'device_timezone_web.dart'
    as platform;

final deviceTimezoneReaderProvider = Provider<Future<String?> Function()>(
  (ref) => readDeviceTimezone,
);

/// Returns the device's timezone ID for server-side calendar calculations.
Future<String?> readDeviceTimezone() async {
  final id = (await platform.readDeviceTimezone())?.trim();
  return id == null || id.isEmpty ? null : id;
}
