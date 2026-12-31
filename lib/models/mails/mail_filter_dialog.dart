import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/models/mails/mail.dart';
import 'package:opengoalz/utils/mail_operations.dart';
import 'package:opengoalz/widgets/small_icon_button.dart';

/// Lets the user choose the types of mails to show, and throw away all the
/// mails of a type. Returns the chosen types, or null when cancelled
Future<Set<MailType>?> showMailFilterDialog(
    BuildContext context, List<Mail> mails, Set<MailType> shown) {
  return showDialog<Set<MailType>>(
    context: context,
    builder: (context) => _MailFilterDialog(mails: mails, shown: shown),
  );
}

class _MailFilterDialog extends StatefulWidget {
  const _MailFilterDialog({required this.mails, required this.shown});

  final List<Mail> mails;
  final Set<MailType> shown;

  @override
  State<_MailFilterDialog> createState() => _MailFilterDialogState();
}

class _MailFilterDialogState extends State<_MailFilterDialog> {
  late final Set<MailType> _shown = {...widget.shown};
  late final List<Mail> _mails = [...widget.mails];

  Future<void> _delete(MailType type, List<Mail> mails) async {
    final isConfirmed = await context.showConfirmationDialog(
        'Move the ${mails.length} mail${mails.length == 1 ? '' : 's'} '
        'of "${type.label}" to the trash?');
    if (!isConfirmed || !mounted) return;
    final isOk =
        await updateMails(context, mails, data: {'date_delete': trashDate()});
    if (isOk && mounted) setState(() => mails.forEach(_mails.remove));
  }

  Widget _tile(MailType type) {
    final mails = _mails.where((mail) => mail.type == type).toList();
    final isShown = _shown.contains(type);
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: isShown,
      onChanged: (value) => setState(
          () => value == true ? _shown.add(type) : _shown.remove(type)),
      title: Row(
        children: [
          Icon(type.icon,
              size: iconSizeSmall,
              color: isShown ? Colors.green : Colors.blueGrey),
          formSpacer6,
          Expanded(
            child: Text('${type.label} (${mails.length})',
                style: TextStyle(fontSize: fontSizeMedium)),
          ),
        ],
      ),
      secondary: SmallIconButton(
        icon: iconMailDelete,
        color: mails.isEmpty ? Colors.grey : Colors.red,
        tooltip: 'Move these mails to the trash',
        onPressed: mails.isEmpty ? null : () => _delete(type, mails),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAll = _shown.length == MailType.values.length;
    return AlertDialog(
      title: const Text('Mails to show'),
      scrollable: true,
      content: SizedBox(
        width: maxWidth * 0.8,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: MailType.values.map(_tile).toList(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: isAll
              ? null
              : () => setState(() => _shown.addAll(MailType.values)),
          child: const Text('Show all'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: persoCancelRow(),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_shown),
          child: persoValidRow('Apply'),
        ),
      ],
    );
  }
}
