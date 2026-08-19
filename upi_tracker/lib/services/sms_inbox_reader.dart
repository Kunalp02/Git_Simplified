import 'package:flutter/services.dart';

import '../models/raw_sms_message.dart';

class SmsInboxReader {
  SmsInboxReader._();
  static final SmsInboxReader instance = SmsInboxReader._();

  static const _channel = MethodChannel('com.upitracker.upi_tracker/sms');

  Future<List<RawSmsMessage>> fetchSince(DateTime since) async {
    return fetchInRange(since: since, until: DateTime.now().add(const Duration(days: 1)));
  }

  Future<List<RawSmsMessage>> fetchInRange({
    required DateTime since,
    required DateTime until,
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'getInboxMessages',
        {
          'sinceMs': since.millisecondsSinceEpoch,
          'untilMs': until.millisecondsSinceEpoch,
        },
      );
      if (raw == null) {
        return [];
      }

      return raw
          .map((item) => RawSmsMessage(
                address: item['address']?.toString() ?? '',
                body: item['body']?.toString() ?? '',
                dateMs: _readInt(item['dateMs']),
              ))
          .where((m) => m.body.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  int _readInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }
}
