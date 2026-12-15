import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/route.dart';
import 'firestore_transport_mapper.dart';
import 'transport_repository.dart';

/// Provides real-time transport schedules from Cloud Firestore.
class FirestoreTransportRepository implements TransportRepository {
  FirestoreTransportRepository({this.firestore, this.transportType});

  final FirebaseFirestore? firestore;
  final String? transportType;

  @override
  Stream<List<TransportRoute>> watchAll() async* {
    final db = firestore ?? FirebaseFirestore.instance;

    Query<Map<String, dynamic>> query = db.collection('routes');

    if (transportType != null) {
      query = query.where('type', isEqualTo: transportType);
    }

    yield* query.snapshots().map((snapshot) {
      final routes = <TransportRoute>[];

      for (final document in snapshot.docs) {
        final data = document.data();

        if (document.id == 'km18' &&
            data['scheduleSource'] == 'iett_api' &&
            data['departures'] == null) {
          continue;
        }
        routes.addAll(
          FirestoreTransportMapper.map(document.id, document.data()),
        );
      }

      return routes;
    });
  }
}
