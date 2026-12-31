import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';

void main() {
  test('the ages follow the choice of retired players', () {
    final criterias = PlayerSearchCriterias();

    criterias.setRetired(true);
    expect(criterias.retired, true);
    expect([criterias.selectedMinAge, criterias.selectedMaxAge], [0, 99]);

    criterias.setRetired(false);
    expect(criterias.retired, false);
    expect([criterias.selectedMinAge, criterias.selectedMaxAge], [15, 35]);
  });

  test('the chosen ages stay when players are not retired either way', () {
    final criterias = PlayerSearchCriterias()
      ..updateAgeAndBirthDate(true, value: 20);

    criterias.setRetired(false);
    criterias.setRetired(null);
    expect(criterias.selectedMinAge, 20);
  });
}
