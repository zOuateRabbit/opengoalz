import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/models/country_service.dart';

import 'fake_server.dart';
import 'rows.dart';

Map<String, dynamic> _country(int id) => {
      'id': id,
      'name': 'Country $id',
      'iso2': 'FR',
      'continents': ['Europe'],
      'is_active': true,
    };

void main() {
  test('the countries of the cards are loaded once', () async {
    final server = FakeServer([
      [_country(1), _country(2)]
    ]);
    final service = CountryService(client: server.client);
    final countries = await Future.wait([1, 2, 2].map(service.fetchCountry));
    expect([for (final country in countries) country.name],
        ['Country 1', 'Country 2', 'Country 2']);
    expect(server.asked.length, 1);
  });

  test('a country with its clubs and players in one request', () async {
    final server = FakeServer([
      {
        ..._country(1),
        'clubs': [clubRow(5)],
        'players': <Object>[],
      }
    ]);
    final country = await CountryService(client: server.client)
        .fetchCountryPage(1, annProfile);
    expect(country.clubsAll.single.name, 'Club 5');
    expect(server.asked.single.queryParameters, {
      'select': '*,clubs(*),players(*)',
      'id': 'eq.1',
      'clubs.order': 'elo_points.desc.nullslast',
      'players.order': 'performance_score_real.desc.nullslast',
    });
  });
}
