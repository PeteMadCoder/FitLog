import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location_plugin/location_plugin_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MethodChannelLocationPlugin platform = MethodChannelLocationPlugin();
  const MethodChannel channel = MethodChannel('location_plugin');
  Object? powerSaveResponse;

  setUp(() {
    powerSaveResponse = {
      'isPowerSaveMode': true,
      'locationPowerSaveMode': 1,
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
          if (methodCall.method == 'getLocationPowerSaveStatus') {
            return powerSaveResponse;
          }
          return '42';
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('getPlatformVersion', () async {
    expect(await platform.getPlatformVersion(), '42');
  });

  test('getLocationPowerSaveStatus parses the native map', () async {
    final status = await platform.getLocationPowerSaveStatus();
    expect(status, isNotNull);
    expect(status!.isPowerSaveMode, isTrue);
    expect(status.locationPowerSaveMode, 1);
    expect(status.mayRestrictGps, isTrue);
  });

  test('getLocationPowerSaveStatus returns null when native returns null',
      () async {
    powerSaveResponse = null;
    expect(await platform.getLocationPowerSaveStatus(), isNull);
  });
}
