import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'widgets/permission_rationale_dialog.dart';

/// Tüm platform izinlerini yöneten merkezi servis.
/// İzin istemeden önce rationale (açıklama) diyaloğu gösterir.
class PermissionService {
  static final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  /// Bluetooth izinlerini ister (öncesinde açıklama diyaloğu gösterir)
  static Future<PermissionResult> requestBluetoothPermissions(BuildContext context) async {
    // 1. Kullanıcıya açıkla
    bool isAgreed = await PermissionRationaleDialog.show(
      context: context,
      type: PermissionType.bluetooth,
    );

    if (!isAgreed) {
      return PermissionResult(allGranted: false, bluetoothGranted: false, cameraGranted: false, deniedPermissions: ['bluetooth_user_declined']);
    }

    // 2. Konum açıklaması (Android eski sürümler için gerekli)
    if (Platform.isAndroid) {
      final androidInfo = await _deviceInfo.androidInfo;
      if (androidInfo.version.sdkInt < 31) {
        if (!context.mounted) return PermissionResult(allGranted: false, bluetoothGranted: false, cameraGranted: false, deniedPermissions: ['timeout']);
        bool locationAgreed = await PermissionRationaleDialog.show(
          context: context,
          type: PermissionType.location,
        );
        if (!locationAgreed) {
          return PermissionResult(allGranted: false, bluetoothGranted: false, cameraGranted: false, deniedPermissions: ['location_user_declined']);
        }
      }
    }

    List<String> denied = [];

    // 3. Gerçek sistem izinlerini iste
    if (Platform.isAndroid) {
      final androidInfo = await _deviceInfo.androidInfo;
      final sdkInt = androidInfo.version.sdkInt;

      if (sdkInt >= 31) {
        final statuses = await [
          Permission.bluetoothScan,
          Permission.bluetoothConnect,
        ].request();

        for (var entry in statuses.entries) {
          if (!entry.value.isGranted) denied.add(entry.key.toString());
        }
      } else {
        final statuses = await [
          Permission.bluetooth,
          Permission.locationWhenInUse,
        ].request();

        for (var entry in statuses.entries) {
          if (!entry.value.isGranted) denied.add(entry.key.toString());
        }
      }
    } else if (Platform.isIOS) {
      final status = await Permission.bluetooth.request();
      if (!status.isGranted) denied.add('bluetooth');
    }

    return PermissionResult(
      allGranted: denied.isEmpty,
      bluetoothGranted: denied.isEmpty,
      cameraGranted: true,
      deniedPermissions: denied,
    );
  }

  /// Kamera iznini ister (öncesinde açıklama diyaloğu gösterir)
  static Future<PermissionResult> requestCameraPermission(BuildContext context) async {
    bool isAgreed = await PermissionRationaleDialog.show(
      context: context,
      type: PermissionType.camera,
    );

    if (!isAgreed) {
      return PermissionResult(allGranted: false, bluetoothGranted: false, cameraGranted: false, deniedPermissions: ['camera_user_declined']);
    }

    final status = await Permission.camera.request();

    return PermissionResult(
      allGranted: status.isGranted,
      bluetoothGranted: true,
      cameraGranted: status.isGranted,
      deniedPermissions: status.isGranted ? [] : ['camera'],
    );
  }

  /// Mikrofon iznini ister
  static Future<PermissionResult> requestMicrophonePermission(BuildContext context) async {
    bool isAgreed = await PermissionRationaleDialog.show(
      context: context,
      type: PermissionType.microphone,
    );

    if (!isAgreed) {
      return PermissionResult(allGranted: false, bluetoothGranted: false, cameraGranted: false, deniedPermissions: ['mic_user_declined']);
    }

    final status = await Permission.microphone.request();

    return PermissionResult(
      allGranted: status.isGranted,
      bluetoothGranted: true,
      cameraGranted: true,
      deniedPermissions: status.isGranted ? [] : ['microphone'],
    );
  }

  /// Kullanıcıyı sistem ayarlarına yönlendirir
  static Future<bool> openSettings() async {
    return await openAppSettings();
  }
}

class PermissionResult {
  final bool allGranted;
  final bool bluetoothGranted;
  final bool cameraGranted;
  final List<String> deniedPermissions;

  PermissionResult({
    required this.allGranted,
    required this.bluetoothGranted,
    required this.cameraGranted,
    required this.deniedPermissions,
  });
}
