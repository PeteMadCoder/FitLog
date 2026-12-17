import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'location_plugin_platform_interface.dart';
import 'location_power_save_status.dart';

/// An implementation of [LocationPluginPlatform] that uses method channels.
class MethodChannelLocationPlugin extends LocationPluginPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('location_plugin');

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>(
      'getPlatformVersion',
    );
    return version;
  }

  @override
  Future<LocationPowerSaveStatus?> getLocationPowerSaveStatus() async {
    final map = await methodChannel.invokeMapMethod<Object?, Object?>(
      'getLocationPowerSaveStatus',
    );
    return map == null ? null : LocationPowerSaveStatus.fromMap(map);
  }
}
