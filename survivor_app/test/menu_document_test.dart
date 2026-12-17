import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/models/admin_entry.dart';
import 'package:survivor_app/models/meal.dart';
import 'package:survivor_app/models/menu_document.dart';

MenuEntry _entry(DateTime date) => MenuEntry(
  id: '1',
  location: DiningLocation.piazza,
  date: date,
  category: 'Pide',
  name: 'Lahmacun',
  priceTl: 90,
  updatedAt: DateTime(2026, 12, 17),
  updatedBy: 'a@b.c',
);

void main() {
  final thursday = DateTime(2026, 12, 17);

  test('a new dish is stored for the weekday of its date', () {
    final doc = menuToDoc(_entry(thursday), null);
    expect(doc['weekdays'], [4]);
    expect(doc['location'], 'piazza');
    expect(doc['servedToday'], isTrue);
    expect(Meal.fromMap(doc, id: '1').servedOn(thursday), isTrue);
  });

  test('editing keeps a multi-day schedule and unknown fields', () {
    final doc = menuToDoc(_entry(thursday), {
      'weekdays': [1, 4],
      'kcal': 300,
    });
    expect(doc['weekdays'], [1, 4]);
    expect(doc.containsKey('kcal'), isFalse); // merge keeps the stored value
    expect(doc.containsKey('servedToday'), isFalse);
  });

  test('seeded dishes without a date use their next served day', () {
    final e = menuFromDoc('y1', {
      'name': 'Mercimek',
      'location': 'yemekhane',
      'weekdays': [1],
    }, thursday)!;
    expect(e.date, DateTime(2026, 12, 21));
    expect(menuFromDoc('x', {'name': 'n'}, thursday), isNull);
  });
}
