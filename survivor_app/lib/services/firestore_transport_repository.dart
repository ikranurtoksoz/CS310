import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/route.dart';
import 'firestore_transport_mapper.dart';
import 'transport_repository.dart';

/// Provides real-time transport schedules from Cloud Firestore.
class FirestoreTransportRepository implements TransportRepository {
  FirestoreTransportRepository({
    FirebaseFirestore? firestore,
    this.transportType,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  final String? transportType;

  @override
  Stream<List<TransportRoute>> watchAll() {
    Query<Map<String, dynamic>> query = _firestore.collection('routes');

    if (transportType != null) {
      query = query.where('type', isEqualTo: transportType);
    }

    return query.snapshots().map((snapshot) {
      final routes = <TransportRoute>[];

      for (final document in snapshot.docs) {
        routes.addAll(
          FirestoreTransportMapper.map(document.id, document.data()),
        );
      }

      return routes;
    });
  }
}
