import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:location_plugin/location_plugin.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'permission_service.g.dart';

/// Service responsible for managing app permissions including Location (GPS)
/// and Bluetooth (sensors).
class PermissionService {
  const PermissionService();

  /// Check if standard foreground location permissions are granted.
  Future<bool> hasLocationPermission() async {
    return await Permission.location.isGranted;
  }

  /// Request standard foreground location permissions.
  Future<bool> requestLocationPermission() async {
    final status = await Permission.location.request();
    return status.isGranted;
  }

  /// Check if background/always location permissions are granted.
  Future<bool> hasBackgroundLocationPermission() async {
    return await Permission.locationAlways.isGranted;
  }

  /// Request background/always location permissions.
  ///
  /// Note: On Android, the foreground location permission must be granted
  /// first before attempting to request "always" location permission.
  Future<bool> requestBackgroundLocationPermission() async {
    if (!await hasLocationPermission()) {
      final locationGranted = await requestLocationPermission();
      if (!locationGranted) {
        return false;
      }
    }
    final status = await Permission.locationAlways.request();
    return status.isGranted;
  }

  /// Check if BLE Bluetooth permissions are granted.
  Future<bool> hasBluetoothPermission() async {
    if (Platform.isAndroid) {
      // Android 12 (API 31) and higher require scan and connect runtime permissions.
      final scanGranted = await Permission.bluetoothScan.isGranted;
      final connectGranted = await Permission.bluetoothConnect.isGranted;
      return scanGranted && connectGranted;
    }
    // iOS uses a single bluetooth permission request.
    return await Permission.bluetooth.isGranted;
  }

  /// Request BLE Bluetooth permissions.
  Future<bool> requestBluetoothPermission() async {
    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();

      return statuses[Permission.bluetoothScan]?.isGranted == true &&
          statuses[Permission.bluetoothConnect]?.isGranted == true;
    }

    final status = await Permission.bluetooth.request();
    return status.isGranted;
  }

  /// Open the system settings page for the app so the user can manually grant permissions.
  Future<bool> openSettings() async {
    return await openAppSettings();
  }

  /// Check if the app is ignoring battery optimizations (Android-only).
  Future<bool> hasIgnoreBatteryOptimizationsPermission() async {
    if (Platform.isAndroid) {
      return await Permission.ignoreBatteryOptimizations.isGranted;
    }
    return true;
  }

  /// Request the user to disable battery optimizations (Android-only).
  Future<bool> requestIgnoreBatteryOptimizationsPermission() async {
    if (Platform.isAndroid) {
      final status = await Permission.ignoreBatteryOptimizations.request();
      return status.isGranted;
    }
    return true;
  }

  /// Whether Android's battery saver may stop or throttle GPS while the
  /// screen is off, which leaves gaps in a recorded route.
  ///
  /// Returns false when the state cannot be read (for example on platforms
  /// without the native location plugin).
  Future<bool> isGpsRestrictedByPowerSaving() async {
    try {
      final status = await LocationPlugin().getLocationPowerSaveStatus();
      return status?.mayRestrictGps ?? false;
    } catch (e) {
      debugPrint('FitLog: could not read battery saver state: $e');
      return false;
    }
  }
}

/// Provider exposing the PermissionService singleton.
@riverpod
PermissionService permissionService(PermissionServiceRef ref) {
  return const PermissionService();
}
