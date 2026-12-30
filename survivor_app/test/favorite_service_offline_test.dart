import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/services/favorite_service.dart';
import 'package:survivor_app/services/route_favorites_repository.dart';

class DelayedRepository extends RouteFavoritesRepository {
  final writes = <Completer<void>>[];
  final controllers = <String, StreamController<Set<String>>>{};

  StreamController<Set<String>> controller(String uid) {
    return controllers.putIfAbsent(
      uid,
      () => StreamController<Set<String>>.broadcast(),
    );
  }

  @override
  Stream<Set<String>> watchFavorites(String uid) {
    return controller(uid).stream;
  }

  Future<void> delayedWrite() {
    final completer = Completer<void>();
    writes.add(completer);
    return completer.future;
  }

  @override
  Future<void> addFavorite(String uid, String routeKey) => delayedWrite();

  @override
  Future<void> removeFavorite(String uid, String routeKey) => delayedWrite();

  Future<void> dispose() async {
    for (final write in writes) {
      if (!write.isCompleted) write.complete();
    }

    for (final controller in controllers.values) {
      await controller.close();
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const km18 = 'Bus|KM18';
  late DelayedRepository repository;

  setUp(() async {
    await FavoriteService.unbindUser();
    SharedPreferences.setMockInitialValues({});
    repository = DelayedRepository();
  });

  tearDown(() async {
    await FavoriteService.unbindUser();
    await repository.dispose();
  });

  test('Adds and removes favorites without waiting for cloud writes', () async {
    await FavoriteService.bindUser('user-a', repository: repository);

    await FavoriteService.addFavorite(km18).timeout(const Duration(seconds: 1));

    expect(FavoriteService.isFavorite(km18), isTrue);
    expect(FavoriteService.hasPendingSync, isTrue);
    expect(repository.writes.first.isCompleted, isFalse);

    final prefs = await SharedPreferences.getInstance();

    expect(prefs.getStringList(FavoriteService.storageKeyFor('user-a')), [
      km18,
    ]);

    repository.controller('user-a').add({});
    await pumpEventQueue();

    expect(FavoriteService.isFavorite(km18), isTrue);

    await FavoriteService.removeFavorite(km18)
        .timeout(const Duration(seconds: 1));

    expect(FavoriteService.isFavorite(km18), isFalse);

    repository.controller('user-a').add({km18});
    await pumpEventQueue();

    expect(FavoriteService.isFavorite(km18), isFalse);

    repository.writes[0].complete();
    repository.writes[1].complete();

    repository.controller('user-a').add({});
    await pumpEventQueue();

    expect(FavoriteService.hasPendingSync, isFalse);
  });

  test('Pending writes do not leak favorites into another account', () async {
    await FavoriteService.bindUser('user-a', repository: repository);
    await FavoriteService.addFavorite(km18);

    await FavoriteService.bindUser('user-b', repository: repository);

    repository.writes.first.complete();
    await pumpEventQueue();

    expect(FavoriteService.currentUid, 'user-b');
    expect(FavoriteService.favorites.value, isEmpty);
  });

  test('Rolls back local change if cloud write is rejected', () async {
    await FavoriteService.bindUser('user-a', repository: repository);
    await FavoriteService.addFavorite(km18);

    repository.writes.first.completeError(StateError('Permission denied'));

    await pumpEventQueue();

    expect(FavoriteService.isFavorite(km18), isFalse);
    expect(FavoriteService.syncError.value, isNotNull);
  });
}
