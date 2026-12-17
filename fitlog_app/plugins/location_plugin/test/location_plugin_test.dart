import 'package:flutter_test/flutter_test.dart';
import 'package:location_plugin/location_plugin.dart';
import 'package:location_plugin/location_plugin_platform_interface.dart';
import 'package:location_plugin/location_plugin_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockLocationPluginPlatform
    with MockPlatformInterfaceMixin
    implements LocationPluginPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');

  @override
  Future<LocationPowerSaveStatus?> getLocationPowerSaveStatus() =>
      Future.value(const LocationPowerSaveStatus(
        isPowerSaveMode: false,
        locationPowerSaveMode: LocationPowerSaveStatus.modeNoChange,
      ));
}

void main() {
  final LocationPluginPlatform initialPlatform = LocationPluginPlatform.instance;

  test('$MethodChannelLocationPlugin is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelLocationPlugin>());
  });

  test('getPlatformVersion', () async {
    LocationPlugin locationPlugin = LocationPlugin();
    MockLocationPluginPlatform fakePlatform = MockLocationPluginPlatform();
    LocationPluginPlatform.instance = fakePlatform;

    expect(await locationPlugin.getPlatformVersion(), '42');
  });

  test('getLocationPowerSaveStatus delegates to the platform', () async {
    LocationPlugin locationPlugin = LocationPlugin();
    LocationPluginPlatform.instance = MockLocationPluginPlatform();

    final status = await locationPlugin.getLocationPowerSaveStatus();
    expect(status!.mayRestrictGps, isFalse);
  });

  group('LocationPowerSaveStatus', () {
    test('no restriction when battery saver is off and mode is no-change', () {
      const status = LocationPowerSaveStatus(
        isPowerSaveMode: false,
        locationPowerSaveMode: LocationPowerSaveStatus.modeNoChange,
      );
      expect(status.mayRestrictGps, isFalse);
    });

    test('battery saver on restricts GPS even with no-change mode', () {
      // Samsung's battery saver can stop GNSS while reporting no-change.
      const status = LocationPowerSaveStatus(
        isPowerSaveMode: true,
        locationPowerSaveMode: LocationPowerSaveStatus.modeNoChange,
      );
      expect(status.mayRestrictGps, isTrue);
    });

    test('a restrictive location mode restricts GPS', () {
      const status = LocationPowerSaveStatus(
        isPowerSaveMode: false,
        locationPowerSaveMode:
            LocationPowerSaveStatus.modeGpsDisabledWhenScreenOff,
      );
      expect(status.mayRestrictGps, isTrue);
    });

    test('fromMap treats missing or malformed values as no restriction', () {
      final status = LocationPowerSaveStatus.fromMap({
        'isPowerSaveMode': 'yes',
        'locationPowerSaveMode': null,
      });
      expect(status.isPowerSaveMode, isFalse);
      expect(status.locationPowerSaveMode, LocationPowerSaveStatus.modeNoChange);
      expect(status.mayRestrictGps, isFalse);
    });
  });
}
