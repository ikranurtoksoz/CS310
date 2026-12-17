import 'package:cloud_firestore/cloud_firestore.dart';

class RouteFavoritesRepository {
  RouteFavoritesRepository({this.firestore});

  final FirebaseFirestore? firestore;

  DocumentReference<Map<String, dynamic>> _user(String uid) {
    return (firestore ?? FirebaseFirestore.instance)
        .collection('users')
        .doc(uid);
  }

  Stream<Set<String>> watchFavorites(String uid) {
    return _user(uid).snapshots().map((snapshot) {
      final data = snapshot.data();
      final favourites = data?['favourites'];

      if (favourites is! Map) {
        return <String>{};
      }

      final routes = favourites['routes'];

      if (routes is! List) {
        return <String>{};
      }

      return routes.whereType<String>().toSet();
    });
  }

  Future<void> addFavorite(String uid, String routeKey) {
    return _user(uid).update({
      'favourites.routes': FieldValue.arrayUnion([routeKey]),
    });
  }

  Future<void> removeFavorite(String uid, String routeKey) {
    return _user(uid).update({
      'favourites.routes': FieldValue.arrayRemove([routeKey]),
    });
  }
}
