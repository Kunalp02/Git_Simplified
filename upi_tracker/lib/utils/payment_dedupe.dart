import '../models/transaction.dart';

/// Helpers to detect and collapse duplicate payment records.
class PaymentDedupe {
  static String normalizeMerchant(String merchant) {
    final m = merchant.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
    if (m.isEmpty || m == 'unknown merchant') {
      return '';
    }
    return m.length > 28 ? m.substring(0, 28) : m;
  }

  static String smsDedupeKey({
    required String address,
    required String body,
    String? reference,
  }) {
    final ref = reference?.trim();
    if (ref != null && ref.isNotEmpty) {
      return 'sms:ref:$ref';
    }
    return smsBodyDedupeKey(address: address, body: body);
  }

  /// Body-only key — used as a fallback so the same SMS cannot import twice
  /// when the parser later extracts a reference.
  static String smsBodyDedupeKey({
    required String address,
    required String body,
  }) {
    final normBody = normalizeSmsBody(body);
    return 'sms:${address.trim()}:$normBody';
  }

  static String normalizeSmsBody(String body) {
    return body.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String notificationDedupeKey({
    required String packageName,
    required double amount,
    required DateTime date,
    String? reference,
    String? merchant,
  }) {
    final ref = reference?.trim();
    if (ref != null && ref.isNotEmpty) {
      return 'notif:ref:$ref';
    }
    final dayKey = '${date.year}-${date.month}-${date.day}';
    final mer = normalizeMerchant(merchant ?? '');
    return 'notif:$packageName:${amount.toStringAsFixed(2)}:$dayKey:$mer';
  }

  /// Stable key to group rows that describe the same real-world payment.
  static String groupKey(Transaction transaction) {
    final ref = transaction.reference?.trim();
    if (ref != null && ref.isNotEmpty) {
      return 'ref:$ref';
    }
    final day = DateTime(
      transaction.smsDate.year,
      transaction.smsDate.month,
      transaction.smsDate.day,
    );
    final mer = normalizeMerchant(transaction.merchant);
    return 'amt:${transaction.amount.toStringAsFixed(2)}:${day.millisecondsSinceEpoch}:$mer';
  }

  static int keeperScore(Transaction transaction) {
    int score = 0;
    if (transaction.source == 'sms') {
      score += 12;
    } else if (transaction.source == 'notification') {
      score += 6;
    }
    if (transaction.reference != null && transaction.reference!.trim().isNotEmpty) {
      score += 10;
    }
    if (normalizeMerchant(transaction.merchant).isNotEmpty) {
      score += 5;
    }
    score += transaction.detailText.length.clamp(0, 240) ~/ 25;
    return score;
  }

  static bool merchantsOverlap(String a, String b) {
    final left = normalizeMerchant(a);
    final right = normalizeMerchant(b);
    if (left.isEmpty || right.isEmpty) {
      return false;
    }
    return left == right || left.contains(right) || right.contains(left);
  }

  static bool textContainsReference(String text, String reference) {
    final ref = reference.trim();
    if (ref.isEmpty || text.isEmpty) {
      return false;
    }
    return text.contains(ref);
  }

  /// Heuristic match for two rows that describe one real payment.
  static bool areDuplicates(Transaction left, Transaction right) {
    if (left.amount != right.amount) {
      return false;
    }

    final leftRef = left.reference?.trim() ?? '';
    final rightRef = right.reference?.trim() ?? '';

    if (leftRef.isNotEmpty && rightRef.isNotEmpty && leftRef == rightRef) {
      return true;
    }

    if (leftRef.isNotEmpty) {
      if (textContainsReference(right.detailText, leftRef) ||
          textContainsReference(right.rawSms, leftRef)) {
        return true;
      }
    }
    if (rightRef.isNotEmpty) {
      if (textContainsReference(left.detailText, rightRef) ||
          textContainsReference(left.rawSms, rightRef)) {
        return true;
      }
    }

    final minutesApart = right.smsDate.difference(left.smsDate).inMinutes.abs();
    if (minutesApart <= 30) {
      return true;
    }

    if (!merchantsOverlap(left.merchant, right.merchant)) {
      return false;
    }

    if (left.source != right.source && minutesApart <= 1440) {
      return true;
    }

    if (left.source == right.source && minutesApart <= 180) {
      return true;
    }

    if (left.source == 'sms' &&
        right.source == 'sms' &&
        normalizeSmsBody(left.detailText) == normalizeSmsBody(right.detailText) &&
        left.detailText.isNotEmpty) {
      return true;
    }

    return false;
  }
}
