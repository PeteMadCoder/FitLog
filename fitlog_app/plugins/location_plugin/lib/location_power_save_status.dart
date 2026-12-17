/// Battery saver state as reported by Android's PowerManager.
class LocationPowerSaveStatus {
  const LocationPowerSaveStatus({
    required this.isPowerSaveMode,
    required this.locationPowerSaveMode,
  });

  /// Builds the status from the map returned by the native plugin.
  /// Missing or malformed values are treated as "no restriction".
  factory LocationPowerSaveStatus.fromMap(Map<Object?, Object?> map) {
    final isPowerSaveMode = map['isPowerSaveMode'];
    final locationMode = map['locationPowerSaveMode'];
    return LocationPowerSaveStatus(
      isPowerSaveMode: isPowerSaveMode is bool && isPowerSaveMode,
      locationPowerSaveMode: locationMode is int ? locationMode : modeNoChange,
    );
  }

  /// PowerManager.LOCATION_MODE_NO_CHANGE: location is not affected.
  static const int modeNoChange = 0;

  /// PowerManager.LOCATION_MODE_GPS_DISABLED_WHEN_SCREEN_OFF.
  static const int modeGpsDisabledWhenScreenOff = 1;

  /// PowerManager.LOCATION_MODE_ALL_DISABLED_WHEN_SCREEN_OFF.
  static const int modeAllDisabledWhenScreenOff = 2;

  /// PowerManager.LOCATION_MODE_FOREGROUND_ONLY.
  static const int modeForegroundOnly = 3;

  /// PowerManager.LOCATION_MODE_THROTTLE_REQUESTS_WHEN_SCREEN_OFF.
  static const int modeThrottleRequestsWhenScreenOff = 4;

  /// Whether battery saver is currently on.
  final bool isPowerSaveMode;

  /// How location behaves under the active battery saver (one of the
  /// `mode*` constants). Always [modeNoChange] while battery saver is off.
  final int locationPowerSaveMode;

  /// Whether the current battery saver settings may stop or throttle GPS
  /// while the screen is off.
  ///
  /// Any active battery saver counts, not only a non-default location mode:
  /// some vendors (Samsung among them) restrict GNSS in their own battery
  /// saver while still reporting [modeNoChange].
  bool get mayRestrictGps =>
      isPowerSaveMode || locationPowerSaveMode != modeNoChange;
}
