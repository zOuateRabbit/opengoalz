import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/player/player_sort.dart';

/// Asks how to sort the players
class PlayerSortButton extends StatelessWidget {
  const PlayerSortButton({super.key, required this.onSort});

  final ValueChanged<PlayerSort> onSort;

  Future<void> _chooseSort(BuildContext context) async {
    final sort = await showModalBottomSheet<PlayerSort>(
      context: context,
      builder: (context) => ListView(
        children: [
          for (final field in PlayerSortField.values)
            ListTile(
              leading: Icon(field.icon, color: Colors.green),
              title:
                  Text(field.title, style: TextStyle(fontSize: fontSizeMedium)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final isAscending in [true, false])
                    IconButton(
                      tooltip: isAscending
                          ? '${field.title}: from min to max'
                          : '${field.title}: from max to min',
                      icon: Icon(
                          isAscending
                              ? Icons.arrow_upward
                              : Icons.arrow_downward,
                          color: Colors.green),
                      onPressed: () => Navigator.of(context)
                          .pop(PlayerSort(field, isAscending: isAscending)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    if (sort != null) onSort(sort);
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Sort players by...',
      onPressed: () => _chooseSort(context),
      icon: Icon(
        Icons.align_horizontal_left_rounded,
        size: iconSizeLarge,
        color: Colors.green,
      ),
    );
  }
}
