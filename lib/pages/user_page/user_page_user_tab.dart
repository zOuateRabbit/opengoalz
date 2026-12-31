import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/stringParser.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/pages/user_page/user_page_add_club_tile.dart';
import 'package:opengoalz/pages/user_page/user_page_add_player_tile.dart';
import 'package:opengoalz/widgets/add_credits_tile.dart';
import 'package:opengoalz/widgets/perso_alert_dialog_box.dart';

class UserPageUserTab extends StatelessWidget {
  final Profile user;

  const UserPageUserTab({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final TextStyle subtitleStyle =
        styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall);

    return ListView(
      children: [
        /// User, opens their history
        ListTile(
          shape: shapePersoRoundedBorder(),
          leading: Icon(iconUser, color: Colors.green, size: iconSizeMedium),
          title: Text(user.username,
              style: TextStyle(
                  fontSize: fontSizeMedium, fontWeight: FontWeight.bold)),
          subtitle: Text('Playing since ${formatDay(user.createdAt)}',
              style: subtitleStyle),
          trailing: Icon(iconHistory, size: iconSizeSmall, color: Colors.green),
          onTap: () => showDialog(
            context: context,
            builder: (context) => _UserEventsDialog(user: user),
          ),
        ),

        if (user.isConnectedUser) ...[
          /// Credits
          ListTile(
            shape: shapePersoRoundedBorder(),
            leading:
                Icon(iconCredits, color: Colors.green, size: iconSizeMedium),
            title: Text.rich(
              TextSpan(text: 'Available credits: ', children: [
                TextSpan(
                  text: user.creditsAvailable.toString(),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.green),
                ),
              ]),
              style: TextStyle(fontSize: fontSizeMedium),
            ),
            subtitle: Text('Use credits to manage more clubs and players',
                style: subtitleStyle),
            trailing: IconButton(
              icon: Icon(Icons.add_card,
                  size: iconSizeMedium, color: Colors.green),
              tooltip: 'Get credits',
              onPressed: () => showDialog(
                context: context,
                builder: (context) => persoAlertDialogWithConstrainedContent(
                  title: const Text('Get more credits'),
                  content: ClaimCreditsTile(user: user),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: persoCancelRow(),
                    ),
                  ],
                ),
              ),
            ),
          ),

          UserPageAddClubTile(user: user),
          UserPageAddPlayerTile(user: user),
        ],
      ],
    );
  }
}

/// What happened to a user, the most recent first
class _UserEventsDialog extends StatefulWidget {
  const _UserEventsDialog({required this.user});

  final Profile user;

  @override
  State<_UserEventsDialog> createState() => _UserEventsDialogState();
}

class _UserEventsDialogState extends State<_UserEventsDialog> {
  late final Future<List<Map<String, dynamic>>> _events = supabase
      .from('profile_events')
      .select('created_at, description')
      .eq('uuid_user', widget.user.id)
      .order('created_at', ascending: false);

  @override
  Widget build(BuildContext context) {
    return persoAlertDialogWithConstrainedContent(
      title: Text('History of ${widget.user.username}'),
      content: FutureBuilder<List<Map<String, dynamic>>>(
        future: _events,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Text('Unable to load the history: ${snapshot.error}');
          }
          final events = snapshot.data;
          if (events == null) {
            return const Padding(
              padding: EdgeInsets.all(20),
              child: preloader,
            );
          }
          if (events.isEmpty) return const Text('Nothing happened yet');
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final event in events)
                ListTile(
                  title: Text.rich(
                    stringParser(context, event['description']),
                    style: TextStyle(fontSize: fontSizeMedium),
                  ),
                  subtitle: Text(
                    formatDate(DateTime.parse(event['created_at']).toLocal()),
                    style:
                        styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall),
                  ),
                  shape: shapePersoRoundedBorder(),
                ),
            ],
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: persoRowWithIcon(Icons.close, 'Close', color: Colors.green),
        ),
      ],
    );
  }
}
