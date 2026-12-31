import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/models/mails/mail.dart';
import 'package:opengoalz/models/mails/mail_widget.dart';
import 'package:opengoalz/utils/mail_operations.dart';

class MailList extends StatelessWidget {
  final List<Mail> mails;
  final bool isTrash;

  const MailList({super.key, required this.mails, required this.isTrash});

  @override
  Widget build(BuildContext context) {
    if (mails.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isTrash ? iconMailDelete : Icons.inbox,
                size: 60, color: Colors.blueGrey),
            formSpacer6,
            Text(
              isTrash ? 'The trash is empty' : 'No mail here',
              style: TextStyle(fontSize: fontSizeMedium),
            ),
          ],
        ),
      );
    }

    final unread = mails.where((mail) => !mail.isRead).toList();
    final read = mails.where((mail) => mail.isRead).toList();

    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            if (unread.isNotEmpty)
              _actionOnAll(
                context,
                unread,
                label: 'Mark all as read',
                icon: Icons.mark_email_read,
                data: () => {'is_read': true},
                done: 'marked as read',
              )
            else
              _actionOnAll(
                context,
                read,
                label: 'Mark all as unread',
                icon: Icons.markunread,
                data: () => {'is_read': false},
                done: 'marked as unread',
              ),
            if (isTrash)
              _actionOnAll(
                context,
                mails,
                label: 'Restore all',
                icon: Icons.restore_from_trash,
                data: () => {'date_delete': null},
                done: 'moved back to the inbox',
              )
            else
              _actionOnAll(
                context,
                mails,
                label: 'Delete all',
                icon: iconMailDelete,
                color: Colors.red,
                data: () => {'date_delete': trashDate()},
                done: 'moved to the trash, deleted in 7 days',
              ),
          ],
        ),
        Expanded(
          child: ListView.builder(
            itemCount: mails.length,
            itemBuilder: (context, index) => MailWidget(
              key: ValueKey(mails[index].id),
              mail: mails[index],
            ),
          ),
        ),
      ],
    );
  }

  Widget _actionOnAll(
    BuildContext context,
    List<Mail> mails, {
    required String label,
    required IconData icon,
    required Map<String, dynamic> Function() data,
    required String done,
    Color color = Colors.green,
  }) {
    final count = '${mails.length} mail${mails.length == 1 ? '' : 's'}';
    return TextButton.icon(
      icon: Icon(icon, color: color, size: iconSizeSmall),
      label: Text(label, style: TextStyle(fontSize: fontSizeSmall)),
      onPressed: () async {
        final isConfirmed =
            await context.showConfirmationDialog('$label ($count)?');
        if (!isConfirmed || !context.mounted) return;
        final isOk = await updateMails(context, mails, data: data());
        if (!isOk || !context.mounted) return;
        context.showSnackBar('$count $done',
            icon: Icon(iconSuccessfulOperation, color: Colors.green));
      },
    );
  }
}
