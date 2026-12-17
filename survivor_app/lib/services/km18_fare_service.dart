import 'package:cloud_firestore/cloud_firestore.dart';

class Km18FareService {
  Km18FareService({this.firestore});

  final FirebaseFirestore? firestore;

  Future<({double? student, double? full})> fetchFares() async {
    try {
      final db = firestore ?? FirebaseFirestore.instance;

      final snapshot = await db
          .collection('routes')
          .doc('km18')
          .get()
          .timeout(const Duration(seconds: 5));

      final data = snapshot.data();

      return (
        student: parseFare(data?['studentFare']),
        full: parseFare(data?['fullFare']),
      );
    } catch (_) {
      return (student: null, full: null);
    }
  }

  static double? parseFare(dynamic value) {
    final number = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');

    if (number == null || !number.isFinite || number < 0) {
      return null;
    }

    return number;
  }
}
