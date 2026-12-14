import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/services/shuttle_schedule_parser.dart';

String schedule(String origin, String destination, List<String> times) {
  return '''
    <div class="date-list">
      <div class="date-list-start">
        <span class="table-title">$origin</span>
      </div>
      <div class="date-list-finish">
        <span class="table-title">$destination</span>
      </div>
      <div class="list">
        ${times.map((t) => '''
          <span class="shuttle-list">$t</span>
        ''').join()}
      </div>
    </div>
  ''';
}

String day(String index, String content) {
  return '''
    <div class="tab-content" data-index="$index">
      $content
    </div>
  ''';
}

String line(String id, String content) {
  return '''
    <div id="route-$id" class="campus-content-area">
      <div class="tab-content-area">
        $content
      </div>
    </div>
  ''';
}

void main() {
  const campus = 'Kamp\u00fcs';
  const kadikoy = 'Kad\u0131k\u00f6y';

  test('parses inbound shuttle schedules', () {
    final html = line('6', day('0', schedule(kadikoy, campus, ['07:00'])));

    final route = ShuttleScheduleParser.parse(html).single;

    expect(route.origin, kadikoy);
    expect(route.destination, 'Sabanci University');
    expect(route.transportType, 'Shuttle');
    expect(route.dayType, 'Weekday');
    expect(route.departureTimes, ['07:00']);
  });

  test('parses outbound shuttle schedules', () {
    final html = line('6', day('0', schedule(campus, kadikoy, ['19:00'])));

    final route = ShuttleScheduleParser.parse(html).single;

    expect(route.origin, 'Sabanci University');
    expect(route.destination, kadikoy);
  });

  test('keeps weekday Saturday and Sunday separate', () {
    final html = line(
      '6',
      day('0', schedule(campus, kadikoy, ['08:00'])) +
          day('1', schedule(campus, kadikoy, ['09:00'])) +
          day('2', schedule(campus, kadikoy, ['10:00'])),
    );

    final routes = ShuttleScheduleParser.parse(html);

    expect(routes.length, 3);

    expect(
      routes.map((r) => r.dayType),
      containsAll(['Weekday', 'Saturday', 'Sunday']),
    );
  });

  test('parses multiple shuttle lines', () {
    final html =
        line('6', day('0', schedule(campus, kadikoy, ['08:00']))) +
        line('9', day('0', schedule(campus, 'Viaport', ['09:00'])));

    final routes = ShuttleScheduleParser.parse(html);

    expect(routes.length, 2);
    expect(routes.map((r) => r.name).toSet().length, 2);
  });

  test('sorts times and removes duplicates', () {
    final html = line(
      '6',
      day('0', schedule(campus, kadikoy, ['19:00', '08:00', '08:00'])),
    );

    final route = ShuttleScheduleParser.parse(html).single;

    expect(route.departureTimes, ['08:00', '19:00']);
  });

  test('ignores times inside descriptions', () {
    final html = line(
      '6',
      day(
        '0',
        schedule(campus, kadikoy, [
          '08:00 <div class="shutte-now-text">09:30</div>',
        ]),
      ),
    );

    final route = ShuttleScheduleParser.parse(html).single;

    expect(route.departureTimes, ['08:00']);
  });

  test('rejects invalid departure times', () {
    final html = line(
      '6',
      day(
        '0',
        schedule(campus, kadikoy, ['25:00', '12:70', '09:00', 'invalid']),
      ),
    );

    final route = ShuttleScheduleParser.parse(html).single;

    expect(route.departureTimes, ['09:00']);
  });

  test('does not invent missing weekend schedules', () {
    final html = line('6', day('0', schedule(campus, kadikoy, ['08:00'])));

    final routes = ShuttleScheduleParser.parse(html);

    expect(routes.length, 1);
    expect(routes.single.dayType, 'Weekday');
  });

  test('merges repeated schedule groups', () {
    final html = line(
      '6',
      day(
        '0',
        schedule(campus, kadikoy, ['08:00']) +
            schedule(campus, kadikoy, ['09:00']),
      ),
    );

    final route = ShuttleScheduleParser.parse(html).single;

    expect(route.departureTimes, ['08:00', '09:00']);
  });

  test('does not invent fare information', () {
    final html = line('6', day('0', schedule(campus, kadikoy, ['08:00'])));

    final route = ShuttleScheduleParser.parse(html).single;

    expect(route.studentFare, isNull);
    expect(route.fullFare, isNull);
  });

  test('rejects HTML without shuttle containers', () {
    expect(
      () => ShuttleScheduleParser.parse('<html></html>'),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects schedules without valid departures', () {
    final html = line('6', day('0', schedule(campus, kadikoy, [])));

    expect(
      () => ShuttleScheduleParser.parse(html),
      throwsA(isA<FormatException>()),
    );
  });

  test('ignores routes unrelated to campus', () {
    final html = line(
      '6',
      day(
        '0',
        schedule('Viaport', kadikoy, ['08:00']) +
            schedule(campus, kadikoy, ['09:00']),
      ),
    );

    final routes = ShuttleScheduleParser.parse(html);

    expect(routes.length, 1);
    expect(routes.single.departureTimes, ['09:00']);
  });
}
