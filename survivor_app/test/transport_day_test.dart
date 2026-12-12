import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/utils/transport_day.dart';

void main() {
  group('TransportDay', () {
    test('converts IETT day codes correctly', () {
      expect(TransportDay.fromIettCode('H'), 'Weekday');
      expect(TransportDay.fromIettCode('C'), 'Saturday');
      expect(TransportDay.fromIettCode('P'), 'Sunday');
    });

    test('returns null for unknown IETT day codes', () {
      expect(TransportDay.fromIettCode('X'), isNull);
      expect(TransportDay.fromIettCode(''), isNull);
    });

    test('identifies weekdays correctly', () {
      for (var day = 7; day <= 11; day++) {
        expect(TransportDay.fromDate(DateTime(2026, 12, day)), 'Weekday');
      }
    });

    test('distinguishes Saturday and Sunday', () {
      expect(TransportDay.fromDate(DateTime(2026, 12, 12)), 'Saturday');

      expect(TransportDay.fromDate(DateTime(2026, 12, 13)), 'Sunday');
    });

    test('supports legacy weekend schedules', () {
      expect(TransportDay.matches('Weekend', 'Saturday'), isTrue);

      expect(TransportDay.matches('Weekend', 'Sunday'), isTrue);

      expect(TransportDay.matches('Weekend', 'Weekday'), isFalse);
    });

    test('does not mix Saturday and Sunday schedules', () {
      expect(TransportDay.matches('Saturday', 'Sunday'), isFalse);

      expect(TransportDay.matches('Sunday', 'Saturday'), isFalse);
    });

    test('identifies schedules applicable today', () {
      final saturday = DateTime(2026, 12, 12);

      expect(TransportDay.isToday('Saturday', now: saturday), isTrue);

      expect(TransportDay.isToday('Weekend', now: saturday), isTrue);

      expect(TransportDay.isToday('Sunday', now: saturday), isFalse);
    });
  });
}
