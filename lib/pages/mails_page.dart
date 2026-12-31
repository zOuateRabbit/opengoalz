import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/mails/mail.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/page_title.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';
import 'package:provider/provider.dart';
import 'package:opengoalz/models/mails/mail_filter_dialog.dart';
import 'package:opengoalz/models/mails/mail_list.dart';

import '../models/club/class/club_widgets.dart';

class MailsPage extends StatefulWidget {
  const MailsPage({super.key});

  static Route<void> route() {
    return MaterialPageRoute(
      builder: (context) => MailsPage(),
    );
  }

  @override
  State<MailsPage> createState() => _MailsPageState();
}

class _MailsPageState extends State<MailsPage> {
  /// Types of the mails to show
  Set<MailType> _shown = MailType.values.toSet();

  bool get _isFiltered => _shown.length < MailType.values.length;

  @override
  Widget build(BuildContext context) {
    return Consumer<UserSessionProvider>(
      builder: (context, session, child) {
        Club club = session.user.selectedClub!;

        /// Mails sent to the club, and to the user
        final List<Mail> mails = [
          ...club.mails,
          ...session.user.mails,
        ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

        /// Get all mails that are not deleted
        final List<Mail> mailsAll =
            mails.where((mail) => mail.dateDelete == null).toList();

        /// Get all mails that are not deleted and filtered
        final mailsFiltered = _applyFilters(mailsAll);

        /// Get all mails that are deleted and filtered
        final mailsTrashFiltered = _applyFilters(
            mails.where((mail) => mail.dateDelete != null).toList());

        return Scaffold(
          appBar: AppBar(
            title: PageTitle('Mails (${mailsAll.length})',
                about: getClubNameClickable(context, club)),
            leading: goBackIconButton(context),
            actions: [
              IconButton(
                tooltip: 'Filter mails',
                icon: Icon(
                  Icons.filter_list,
                  size: iconSizeMedium,
                  color: _isFiltered ? Colors.orange : Colors.green,
                ),
                onPressed: () async {
                  final shown =
                      await showMailFilterDialog(context, mailsAll, _shown);
                  if (shown == null || !mounted) return;
                  setState(() => _shown = shown);
                },
              ),
            ],
          ),
          body: MaxWidthContainer(
            child: DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  TabBar(
                    tabs: [
                      buildTabWithIcon(
                          icon: Icons.inbox,
                          text: 'Inbox (${mailsFiltered.length})'),
                      buildTabWithIcon(
                          icon: iconMailDelete,
                          text: 'Trash (${mailsTrashFiltered.length})'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        MailList(mails: mailsFiltered, isTrash: false),
                        MailList(mails: mailsTrashFiltered, isTrash: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Mail> _applyFilters(List<Mail> mails) =>
      mails.where((mail) => _shown.contains(mail.type)).toList();
}
