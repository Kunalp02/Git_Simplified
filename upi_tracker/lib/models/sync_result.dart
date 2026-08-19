class SyncResult {
  final String monthLabel;
  final int smsScanned;
  final int smsImported;
  final int notificationScanned;
  final int notificationImported;

  const SyncResult({
    this.monthLabel = '',
    this.smsScanned = 0,
    this.smsImported = 0,
    this.notificationScanned = 0,
    this.notificationImported = 0,
  });

  int get totalImported => smsImported + notificationImported;

  bool get hasActivity => totalImported > 0 || smsScanned > 0 || notificationScanned > 0;
}
