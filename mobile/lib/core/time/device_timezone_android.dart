import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('com.gymtracker.app/device_timezone');

Future<String?> readDeviceTimezone() async {
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return null;
  }
  try {
    return await _channel.invokeMethod<String>('getTimeZone');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}
