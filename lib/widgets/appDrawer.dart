import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/functions/stringFunctions.dart';
import 'package:opengoalz/models/club/page/club_page.dart';
import 'package:opengoalz/models/league/page/league_page.dart';
import 'package:opengoalz/models/mails/mailsWidget.dart';
import 'package:opengoalz/models/player/pages/players_page.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/pages/calendar_page.dart';
import 'package:opengoalz/pages/chat_page.dart';
import 'package:opengoalz/pages/country/country_page.dart';
import 'package:opengoalz/pages/finances_page.dart';
import 'package:opengoalz/pages/games_page.dart';
import 'package:opengoalz/pages/mails_page.dart';
import 'package:opengoalz/pages/multiverse_page.dart';
import 'package:opengoalz/pages/scouts_page/scouts_page.dart';
import 'package:opengoalz/pages/staff_page.dart';
import 'package:opengoalz/pages/teamCompsPage.dart';
import 'package:opengoalz/pages/transfer_page.dart';
import 'package:opengoalz/pages/user_page/user_page.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:provider/provider.dart';

/// Menu of the app: every page of the selected club, then of the world
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final Profile user = Provider.of<UserSessionProvider>(context).user;
    final Club? club = user.selectedClub;

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            _DrawerTile(
              icon: iconUser,
              color: user.isConnectedUser ? Colors.green : Colors.blue,
              title: user.username,
              subtitle: user.isConnectedUser ? null : 'You are visiting them',
              page: () => const UserPage(),
            ),
            if (club != null) ...[
              _DrawerTile(
                icon: iconClub,
                title: club.name,
                subtitle: '${positionWithIndex(club.clubData.posLeague)} with '
                    '${club.clubData.leaguePoints} points',
                page: () => ClubPage(idClub: club.id),
              ),
              const _DrawerSection('Club'),
              _DrawerTile(
                icon: iconCalendar,
                title: 'Calendar',
                page: () => CalendarPage(idClub: club.id),
              ),
            ] else
              const _DrawerSection('No club selected'),
            _DrawerTile(
              icon: iconMails,
              title: 'Mails',
              unread: countUnreadMails(user),
              // The page needs a club
              page: club == null ? null : () => const MailsPage(),
            ),
            if (club != null) ...[
              _DrawerTile(
                icon: iconCash,
                title: 'Finances',
                trailing: Text(
                  persoFormatCurrency(club.clubData.cash),
                  style: TextStyle(
                    fontSize: fontSizeSmall,
                    fontWeight: FontWeight.bold,
                    color: club.clubData.cash >= 0 ? Colors.green : Colors.red,
                  ),
                ),
                page: () => FinancesPage(club: club),
              ),
              _DrawerTile(
                icon: iconStaff,
                title: 'Staff',
                page: () => StaffPage(idClub: club.id),
              ),
              _DrawerTile(
                icon: iconScouts,
                title: 'Scouts',
                page: () => const ScoutsPage(),
              ),
              _DrawerTile(
                icon: iconTransfers,
                title: 'Transfers',
                page: () => TransferPage(idClub: club.id),
              ),
              const _DrawerSection('Team'),
              _DrawerTile(
                icon: iconPlayers,
                title: 'Players',
                page: () => PlayersPage(
                  playerSearchCriterias:
                      PlayerSearchCriterias(idClub: [club.id], retired: false),
                ),
              ),
              _DrawerTile(
                icon: iconGames,
                title: 'Games',
                page: () => GamesPage(idClub: club.id),
              ),
              _DrawerTile(
                icon: iconTeamComp,
                title: 'Line-ups',
                page: () => TeamCompsPage(
                    idClub: club.id, seasonNumber: club.seasonNumber ?? 1),
              ),
              _DrawerTile(
                icon: iconLeague,
                title: 'League',
                page: () => LeaguePage(
                    idLeague: club.idLeague, idSelectedClub: club.id),
              ),
            ],
            const _DrawerSection('World'),
            _DrawerTile(
              icon: iconChat,
              title: 'Chat',
              page: () => const ChatPage(),
            ),
            _DrawerTile(
              icon: iconMultiverseSpeed,
              title: 'Multiverses',
              page: () => MultiversePage(idMultiverse: club?.idMultiverse),
            ),
            if (club != null)
              _DrawerTile(
                icon: iconCountries,
                title: 'Countries',
                page: () => CountryPage(
                    idCountry: club.idCountry, idMultiverse: club.idMultiverse),
              ),
          ],
        ),
      ),
    );
  }
}

class _DrawerSection extends StatelessWidget {
  const _DrawerSection(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(
            title,
            style: TextStyle(
              fontSize: fontSizeSmall,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ],
    );
  }
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    required this.title,
    required this.page,
    this.subtitle,
    this.trailing,
    this.color = Colors.green,
    this.unread = 0,
  });

  final IconData icon;
  final String title;

  /// Null when the page can not be opened
  final Widget Function()? page;
  final String? subtitle;
  final Widget? trailing;
  final Color color;
  final int unread;

  @override
  Widget build(BuildContext context) {
    final openPage = page;
    return ListTile(
      dense: true,
      enabled: openPage != null,
      leading: Badge.count(
        count: unread,
        isLabelVisible: unread > 0,
        child: Icon(icon,
            size: iconSizeSmall, color: openPage == null ? Colors.grey : color),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: fontSizeMedium),
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: TextStyle(fontSize: fontSizeSmall)),
      trailing: trailing,
      onTap: openPage == null
          ? null
          : () {
              // Closes the menu, so that it is not open when coming back
              Navigator.of(context)
                ..pop()
                ..push(MaterialPageRoute(builder: (_) => openPage()));
            },
    );
  }
}
