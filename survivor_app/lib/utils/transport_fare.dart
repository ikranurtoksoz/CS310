import '../models/route.dart';

String formatTransportFare(TransportRoute route) {
  final isShuttle = route.transportType == 'Shuttle';

  final firstLabel = isShuttle ? 'SUCard' : 'Student';
  final secondLabel = isShuttle ? 'Ticket' : 'Full';

  String format(double? fare) {
    if (fare == null || !fare.isFinite || fare < 0) {
      return 'N/A';
    }

    return '${fare.toStringAsFixed(2)} TL';
  }

  return '$firstLabel: ${format(route.studentFare)} | '
      '$secondLabel: ${format(route.fullFare)}';
}
