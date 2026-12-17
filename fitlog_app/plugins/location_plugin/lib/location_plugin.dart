import 'location_plugin_platform_interface.dart';
import 'location_power_save_status.dart';

export 'location_power_save_status.dart';

class LocationPlugin {
  Future<String?> getPlatformVersion() {
    return LocationPluginPlatform.instance.getPlatformVersion();
  }

  /// Returns the current battery saver state, or null if unavailable.
  Future<LocationPowerSaveStatus?> getLocationPowerSaveStatus() {
    return LocationPluginPlatform.instance.getLocationPowerSaveStatus();
  }
}
