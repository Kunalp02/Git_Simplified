import 'package:flutter/services.dart';

import 'payment_parser.dart';

class ActiveNotificationPayload {
  final String id;
  final String packageName;
  final String title;
  final String text;
  final int postTimeMs;

  const ActiveNotificationPayload({
    required this.id,
    required this.packageName,
    required this.title,
    required this.text,
    required this.postTimeMs,
  });

  factory ActiveNotificationPayload.fromMap(Map<dynamic, dynamic> map) {
    return ActiveNotificationPayload(
      id: map['id']?.toString() ?? '',
      packageName: map['packageName']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      text: map['text']?.toString() ?? '',
      postTimeMs: _readInt(map['postTimeMs']),
    );
  }

  static int _readInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return 0;
  }

  bool get isPaymentRelated =>
      PaymentParser.isPaymentPackage(packageName) ||
      PaymentParser.parseText(text, title: title, packageName: packageName) != null;
}

class ActiveNotificationReader {
  ActiveNotificationReader._();
  static final ActiveNotificationReader instance = ActiveNotificationReader._();

  static const _channel = MethodChannel('com.upitracker.upi_tracker/notifications');

  Future<List<ActiveNotificationPayload>> fetchActiveNotifications() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('getActiveNotifications');
      if (raw == null) {
        return [];
      }

      return raw
          .map((item) => ActiveNotificationPayload.fromMap(
                Map<dynamic, dynamic>.from(item as Map),
              ))
          .where((item) => item.packageName.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }
}
