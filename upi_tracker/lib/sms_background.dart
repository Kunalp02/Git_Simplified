import 'package:telephony/telephony.dart';

import 'services/sync_service.dart';

@pragma('vm:entry-point')
void smsBackgroundMessageHandler(SmsMessage message) async {
  await SyncService.instance.handleIncomingSms(message);
}
