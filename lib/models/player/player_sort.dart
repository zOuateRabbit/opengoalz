import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/player/class/player.dart';

/// What players can be sorted by: in the database with [column], or on screen
/// with [value]
enum PlayerSortField {
  // Sorted by birth date: the youngest have the latest one
  age('Age', iconAge, 'date_birth', isColumnReversed: true),
  surname('Surname', Icons.sort_by_alpha_outlined, 'surname'),
  lastName('Last Name', Icons.sort_by_alpha_outlined, 'last_name'),
  firstName('First Name', Icons.sort_by_alpha_outlined, 'first_name'),
  shirtNumber('Shirt Number', iconShirt, 'shirt_number'),
  expenses('Expenses', iconMoney, 'expenses_expected'),
  sellDate('Sell Date', iconTransfers, 'date_bid_end'),
  injuryEndDate('Injury End Date', iconInjury, 'date_end_injury'),
  keeper('Keeper', iconStats, 'keeper'),
  defense('Defense', iconStats, 'defense'),
  passes('Passes', iconStats, 'passes'),
  playmaking('Playmaking', iconStats, 'playmaking'),
  winger('Winger', iconStats, 'winger'),
  scoring('Scoring', iconStats, 'scoring'),
  freekick('Free Kicks', iconStats, 'freekick');

  const PlayerSortField(this.title, this.icon, this.column,
      {this.isColumnReversed = false});

  final String title;
  final IconData icon;
  final String column;
  final bool isColumnReversed;

  Comparable<Object>? value(Player player) => switch (this) {
        age => player.age,
        surname => player.surName,
        lastName => player.lastName,
        firstName => player.firstName,
        shirtNumber => player.shirtNumber,
        expenses => player.expensesExpected,
        sellDate => player.dateBidEnd,
        injuryEndDate => player.dateEndInjury,
        keeper => player.keeper,
        defense => player.defense,
        passes => player.passes,
        playmaking => player.playmaking,
        winger => player.winger,
        scoring => player.scoring,
        freekick => player.freekick,
      } as Comparable<Object>?;
}

class PlayerSort {
  const PlayerSort(this.field, {required this.isAscending});

  final PlayerSortField field;
  final bool isAscending;

  bool get isColumnAscending => isAscending != field.isColumnReversed;

  /// The players without a value are always last, like in the database
  int compare(Player a, Player b) {
    final valueA = field.value(a);
    final valueB = field.value(b);
    if (valueA == null || valueB == null) {
      return valueA == valueB ? 0 : (valueA == null ? 1 : -1);
    }
    return isAscending ? valueA.compareTo(valueB) : valueB.compareTo(valueA);
  }
}
