import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class KioskModeService {
  static const MethodChannel _channel =
      MethodChannel('com.example.flutter_application_1/kiosk');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> enable() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('enableKioskMode');
    } on Exception {
      // Abaikan saat lock task tidak didukung atau di environment test.
    }
  }

  static Future<void> disable() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('disableKioskMode');
    } on Exception {
      // Abaikan saat lock task tidak didukung atau di environment test.
    }
  }
}
