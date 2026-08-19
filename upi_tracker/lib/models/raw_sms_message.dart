class RawSmsMessage {
  final String address;
  final String body;
  final int dateMs;

  const RawSmsMessage({
    required this.address,
    required this.body,
    required this.dateMs,
  });
}
