class TransportAnnouncement {
  const TransportAnnouncement({
    required this.routeCode,
    required this.routeName,
    required this.type,
    required this.updatedAt,
    required this.message,
  });

  final String routeCode;
  final String routeName;
  final String type;
  final String updatedAt;
  final String message;

  factory TransportAnnouncement.fromJson(Map<String, dynamic> json) {
    String readString(String key) {
      final value = json[key];

      if (value is! String) {
        throw FormatException('Invalid announcement field: $key');
      }

      return value;
    }

    return TransportAnnouncement(
      routeCode: readString('route_code'),
      routeName: readString('route_name'),
      type: readString('type'),
      updatedAt: readString('updated_at'),
      message: readString('message'),
    );
  }
}
