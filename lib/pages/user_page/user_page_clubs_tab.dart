import 'package:flutter/material.dart';
import 'package:opengoalz/models/club/others/clubCardWidget.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/pages/user_page/user_page_add_club_tile.dart';

class UserPageClubsTab extends StatelessWidget {
  final Profile user;

  const UserPageClubsTab({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        if (user.isConnectedUser) UserPageAddClubTile(user: user),
        for (final (index, club) in user.clubs.indexed)
          getClubCard(context, user, club, index),
      ],
    );
  }
}
