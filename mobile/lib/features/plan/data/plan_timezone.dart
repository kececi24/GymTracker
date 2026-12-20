import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

final _locations = _loadLocations();

Map<String, tz.Location> _loadLocations() {
  tz_data.initializeTimeZones();
  return tz.timeZoneDatabase.locations;
}

DateTime planLocalNow(String timezone, {DateTime? instant}) {
  final location = _locations[timezone] ?? tz.UTC;
  final local = tz.TZDateTime.from(instant ?? DateTime.now(), location);
  return DateTime.utc(
    local.year,
    local.month,
    local.day,
    local.hour,
    local.minute,
    local.second,
    local.millisecond,
    local.microsecond,
  );
}
