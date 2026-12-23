import 'dart:js_interop';

@JS('Intl.DateTimeFormat')
extension type _DateTimeFormat._(JSObject _) implements JSObject {
  external factory _DateTimeFormat();

  external _DateTimeFormatOptions resolvedOptions();
}

extension type _DateTimeFormatOptions._(JSObject _) implements JSObject {
  external String? get timeZone;
}

Future<String?> readDeviceTimezone() async =>
    _DateTimeFormat().resolvedOptions().timeZone;
