import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/dialogs/player_notes_dialog_box.dart';

/// Widget that displays a player's small notes count with an interactive icon
///
/// Shows:
/// - Green notes icon with the count of small notes
/// - Clickable to open notes dialog for viewing/editing
/// - Tooltip showing the actual notes content
class PlayerSmallNotesIcon extends StatelessWidget {
  /// The player whose notes to display
  final Player player;

  /// Optional custom icon for notes
  final IconData? customIcon;

  /// Optional custom color for the icon
  final Color? iconColor;

  /// Optional custom text style for the notes count
  final TextStyle? countTextStyle;

  const PlayerSmallNotesIcon({
    super.key,
    required this.player,
    this.customIcon,
    this.iconColor,
    this.countTextStyle,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _openNotesDialog(context),
      child: Tooltip(
        message: _getTooltipMessage(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              size: iconSizeSmall,
              customIcon ?? iconNotesSmall,
              color: iconColor ?? Colors.green,
            ),
            _buildNotesCountText(),
          ],
        ),
      ),
    );
  }

  /// Opens the notes dialog for viewing/editing player notes
  void _openNotesDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => PlayerNotesDialogBox(player: player),
    );
  }

  /// Returns tooltip message showing the player's notes
  String _getTooltipMessage() {
    return [
      if (_showClubNotes) 'Notes: ${player.notes}',
      if (player.isEmbodiedByCurrentUser) 'My note: ${player.userNotes}',
    ].join('\n');
  }

  /// The user who only embodies the player has their own note instead
  bool get _showClubNotes =>
      player.isPartOfClubOfCurrentUser || !player.isEmbodiedByCurrentUser;

  /// Builds the notes count text widget
  Widget _buildNotesCountText() {
    return Text(
      _showClubNotes ? player.notesSmall : '',
      style: countTextStyle ??
          TextStyle(
            fontSize: fontSizeSmall,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.bold,
          ),
    );
  }
}
