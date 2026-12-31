import 'package:flutter/material.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/club/class/club_widgets.dart';
import 'package:opengoalz/models/club/club_names.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/error_text_widget.dart';
import 'package:opengoalz/widgets/live_builder.dart';
import 'package:provider/provider.dart';

/// Widget that displays a clickable club name from its ID
///
/// Fetches the club with [clubNames] or shows "No Club" placeholder if ID is 0
class ClubNameClickable extends StatelessWidget {
  /// The club ID to fetch data for
  final int idClub;

  const ClubNameClickable({
    super.key,
    required this.idClub,
  });

  @override
  Widget build(BuildContext context) {
    // Special case: ID 0 means no club
    if (idClub == 0) {
      return _buildNoClubWidget();
    }

    return _buildClubWidget(context);
  }

  /// Builds the "No Club" placeholder widget
  Widget _buildNoClubWidget() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(iconClub, size: iconSizeSmall, color: Colors.orange),
        Text(' No Club',
            style: TextStyle(fontSize: fontSizeMedium, color: Colors.orange)),
      ],
    );
  }

  /// Builds the name of the club once it is loaded
  Widget _buildClubWidget(BuildContext context) {
    return LiveBuilder<Map<String, dynamic>?>(
      id: idClub,
      open: () => clubNames.fetch(idClub).asStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          // As high as the name: the border of a list tile does not follow when
          // the tile gets higher later
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('', style: TextStyle(fontSize: fontSizeMedium)),
              const SizedBox(width: 60, child: LinearProgressIndicator()),
            ],
          );
        }

        if (snapshot.hasError) {
          return ErrorTextWidget(snapshot.error.toString());
        }

        if (snapshot.data != null) {
          return getClubNameClickable(
              context,
              Club.fromMap(
                  snapshot.data!,
                  Provider.of<UserSessionProvider>(context, listen: false)
                      .user));
        }

        // Fallback case
        return _buildNoClubWidget();
      },
    );
  }
}
