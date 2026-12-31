import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/models/club/club_names.dart';

import 'fake_server.dart';
import 'rows.dart';

void main() {
  test('the names asked together come with one request', () async {
    final server = FakeServer([
      [clubRow(2), clubRow(1)],
      [clubRow(1)]
    ]);
    final names = ClubNames(client: server.client);
    final rows = await Future.wait([1, 2, 1, 9].map(names.fetch));
    expect([for (final row in rows) row?['name']],
        ['Club 1', 'Club 2', 'Club 1', null]);
    expect(server.asked.single.queryParameters['id'], 'in.(1,2,9)');

    await names.fetch(1); // Asked later: loaded again, it may have changed
    expect(server.asked.length, 2);
  });
}
