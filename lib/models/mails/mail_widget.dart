import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/functions/stringParser.dart';
import 'package:opengoalz/models/mails/mail.dart';
import 'package:opengoalz/utils/mail_operations.dart';
import 'package:opengoalz/widgets/small_icon_button.dart';

/// A mail of the list: opens to show the message, which marks it as read
class MailWidget extends StatefulWidget {
  final Mail mail;

  const MailWidget({super.key, required this.mail});

  @override
  State<MailWidget> createState() => _MailWidgetState();
}

class _MailWidgetState extends State<MailWidget> {
  Mail get mail => widget.mail;

  /// Writes [data] in the database, then shows the change
  Future<bool> _update(Map<String, dynamic> data, VoidCallback change) async {
    final updated = mail;
    final isOk = await updateMails(context, [updated], data: data);
    if (!isOk || !mounted) return false;
    setState(change);
    return true;
  }

  Future<void> _setRead(bool isRead) =>
      _update({'is_read': isRead}, () => mail.isRead = isRead);

  Future<void> _toggleFavorite() {
    final isFavorite = !mail.isFavorite;
    return _update(
        {'is_favorite': isFavorite}, () => mail.isFavorite = isFavorite);
  }

  Future<void> _delete() => _update({'date_delete': trashDate()},
      () => mail.dateDelete = DateTime.now().add(const Duration(days: 7)));

  Future<void> _restore() async {
    final isOk =
        await _update({'date_delete': null}, () => mail.dateDelete = null);
    if (!isOk || !mounted) return;
    context.showSnackBar('The mail is back in your inbox',
        icon: const Icon(Icons.mark_email_read, color: Colors.green));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final sender = mail.userNameFrom ?? mail.senderRole ?? 'Deleted user';
    final isThisYear = mail.createdAt.year == DateTime.now().year;
    final date = DateFormat(isThisYear ? 'd MMM, HH:mm' : 'd MMM yyyy, HH:mm')
        .format(mail.createdAt);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(
            color: mail.isRead ? colors.outlineVariant : colors.primary),
        borderRadius: BorderRadius.circular(8),
        color: mail.isRead ? null : colors.primary.withValues(alpha: 0.08),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          tilePadding: const EdgeInsets.only(left: 12, right: 4),
          shape: const Border(),
          controlAffinity: ListTileControlAffinity.leading,
          leading: Icon(mail.type.icon,
              color: mail.isRead ? Colors.blueGrey : Colors.green),
          title: Text.rich(
            stringParser(context, mail.title),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: fontSizeMedium,
              fontWeight: mail.isRead ? FontWeight.normal : FontWeight.bold,
            ),
          ),
          subtitle: Text(
            '$sender · $date',
            style: TextStyle(
                fontSize: fontSizeSmall, color: colors.onSurfaceVariant),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SmallIconButton(
                icon: mail.isFavorite ? Icons.favorite : Icons.favorite_border,
                color: mail.isFavorite ? Colors.red : Colors.blueGrey,
                tooltip: mail.isFavorite
                    ? 'Remove from the favorites'
                    : 'Add to the favorites',
                onPressed: _toggleFavorite,
              ),
              if (mail.dateDelete == null)
                SmallIconButton(
                  icon: iconMailDelete,
                  color: Colors.red,
                  tooltip: 'Move to the trash',
                  onPressed: _delete,
                )
              else
                SmallIconButton(
                  icon: Icons.restore_from_trash,
                  color: Colors.green,
                  tooltip: 'Move back to the inbox',
                  onPressed: _restore,
                ),
            ],
          ),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          onExpansionChanged: (isExpanded) {
            if (isExpanded && !mail.isRead) _setRead(true);
          },
          children: [
            Text.rich(
              stringParser(context, mail.message ?? 'Empty message'),
              style: TextStyle(fontSize: fontSizeMedium),
            ),
            if (mail.isRead)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: Icon(Icons.markunread, size: iconSizeSmall),
                  label: const Text('Mark as unread'),
                  onPressed: () => _setRead(false),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
