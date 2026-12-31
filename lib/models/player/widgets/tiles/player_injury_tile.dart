import 'dart:math';

import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/player/class/player.dart';

/// Widget that displays a player's injury information
///
/// Shows:
/// - Red injury icon
/// - Number of days remaining for recovery
/// - Recovery text description
///
/// Note: Should only be displayed when player.dateEndInjury is not null
class PlayerInjuryTile extends StatelessWidget {
  /// The player whose injury information to display
  final Player player;

  const PlayerInjuryTile({
    super.key,
    required this.player,
  });

  @override
  Widget build(BuildContext context) {
    // Safety check - should not be null when this widget is used
    if (player.dateEndInjury == null) {
      return const SizedBox.shrink();
    }

    final daysLeft = _calculateDaysLeft();

    return ListTile(
      shape: shapePersoRoundedBorder(Colors.red),
      leading: Icon(
        Icons.personal_injury_outlined,
        size: iconSizeMedium,
        color: Colors.red,
      ),
      title: Text(
        '$daysLeft day${daysLeft == 1 ? '' : 's'} left',
        style: TextStyle(fontSize: fontSizeMedium, fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        'Recovery from injury',
        style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall),
      ),
    );
  }

  /// Calculates the number of days left for recovery
  int _calculateDaysLeft() =>
      max(0, player.dateEndInjury!.difference(DateTime.now()).inDays);
}
