import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:url_launcher/url_launcher.dart';

/// Dart bridge to the Android Kotlin module `HomigoNative` (`pk.homigocare/native`).
/// Every call is wrapped in try/catch with safe Dart fallbacks so a native failure
/// never crashes a screen (§11.1).
class NativeBridge {
  static const MethodChannel _channel = MethodChannel('pk.homigocare/native');

  /// Compresses image to <= [maxBytes] (default 500 KB) and max dimension [maxSide]
  /// (default 1080 px) with EXIF orientation baked in. Falls back to pure-Dart `image`.
  static Future<String> compressImage(
    String path, {
    int maxBytes = 500 * 1024,
    int maxSide = 1080,
  }) async {
    try {
      final String? result = await _channel.invokeMethod<String>(
        'compressImage',
        <String, dynamic>{
          'path': path,
          'maxBytes': maxBytes,
          'maxSide': maxSide,
        },
      );
      if (result != null && result.isNotEmpty) {
        return result;
      }
    } catch (e) {
      debugPrint('NativeBridge.compressImage fallback: $e');
    }
    return _dartCompressFallback(path, maxBytes: maxBytes, maxSide: maxSide);
  }

  static Future<String> _dartCompressFallback(
    String path, {
    required int maxBytes,
    required int maxSide,
  }) async {
    try {
      final File input = File(path);
      if (!await input.exists()) return path;
      final Uint8List rawBytes = await input.readAsBytes();
      if (rawBytes.lengthInBytes <= maxBytes &&
          path.toLowerCase().endsWith('.jpg')) {
        return path;
      }
      img.Image? decoded = img.decodeImage(rawBytes);
      if (decoded == null) return path;

      decoded = img.bakeOrientation(decoded);
      if (decoded.width > maxSide || decoded.height > maxSide) {
        decoded = decoded.width >= decoded.height
            ? img.copyResize(decoded, width: maxSide)
            : img.copyResize(decoded, height: maxSide);
      }

      int quality = 88;
      Uint8List encoded = Uint8List.fromList(img.encodeJpg(decoded, quality: quality));
      while (encoded.lengthInBytes > maxBytes && quality > 36) {
        quality -= 10;
        encoded = Uint8List.fromList(img.encodeJpg(decoded, quality: quality));
      }

      final Directory tempDir = Directory.systemTemp;
      final File outFile = File(
        '${tempDir.path}/homigo_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await outFile.writeAsBytes(encoded, flush: true);
      return outFile.path;
    } catch (_) {
      return path;
    }
  }

  /// Opens phone dialer without requiring CALL_PHONE permission.
  static Future<bool> openDialer(String number) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>(
        'openDialer',
        <String, dynamic>{'number': number},
      );
      if (ok == true) return true;
    } catch (e) {
      debugPrint('NativeBridge.openDialer fallback: $e');
    }
    try {
      final Uri uri = Uri(scheme: 'tel', path: number.trim());
      return await launchUrl(uri);
    } catch (_) {
      return false;
    }
  }

  /// Opens native Android share sheet.
  static Future<bool> shareText(String text) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>(
        'shareText',
        <String, dynamic>{'text': text},
      );
      return ok ?? false;
    } catch (e) {
      debugPrint('NativeBridge.shareText fallback: $e');
      return false;
    }
  }

  /// Launches CalendarContract insert intent (no calendar permissions needed).
  static Future<bool> addToCalendar({
    required String title,
    required String description,
    required int startMs,
    required int endMs,
    required String location,
  }) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>(
        'addToCalendar',
        <String, dynamic>{
          'title': title,
          'description': description,
          'startMs': startMs,
          'endMs': endMs,
          'location': location,
        },
      );
      return ok ?? false;
    } catch (e) {
      debugPrint('NativeBridge.addToCalendar failed: $e');
      return false;
    }
  }

  /// Schedules a local 1-hour-before appointment reminder via WorkManager.
  static Future<bool> scheduleReminder({
    required String id,
    required String title,
    required String body,
    required int triggerMs,
  }) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>(
        'scheduleReminder',
        <String, dynamic>{
          'id': id,
          'title': title,
          'body': body,
          'triggerMs': triggerMs,
        },
      );
      return ok ?? false;
    } catch (e) {
      debugPrint('NativeBridge.scheduleReminder fallback (skipped): $e');
      return false;
    }
  }

  static Future<bool> cancelReminder(String id) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>(
        'cancelReminder',
        <String, dynamic>{'id': id},
      );
      return ok ?? false;
    } catch (e) {
      debugPrint('NativeBridge.cancelReminder fallback (skipped): $e');
      return false;
    }
  }
}
