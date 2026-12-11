import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Optional FCM listener ([ADD-13]) — wrapped defensively so Spark/unconfigured
/// projects never crash or block app boot.
abstract final class FcmService {
  static Future<void> initOptional({
    void Function(RemoteMessage message)? onForegroundMessage,
  }) async {
    try {
      final FirebaseMessaging messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
        onForegroundMessage?.call(msg);
      });
    } catch (e) {
      debugPrint('[FcmService] Optional FCM init skipped: $e');
    }
  }
}
