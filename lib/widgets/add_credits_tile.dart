import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/postgresql_requests.dart';

/// Free credits, once a week. The amount and the delay are decided by the
/// server (users_claim_free_credits), the ones here are only displayed.
class ClaimCreditsTile extends StatelessWidget {
  static const int freeCredits = 500;
  static const Duration delay = Duration(days: 7);

  final Profile user;

  const ClaimCreditsTile({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final DateTime? nextClaim = user.dateLastCreditsClaim?.add(delay);
    final bool canClaim =
        nextClaim == null || !nextClaim.isAfter(DateTime.now());

    return ListTile(
      enabled: canClaim,
      leading: Icon(Icons.add_card,
          size: iconSizeMedium, color: canClaim ? Colors.green : Colors.grey),
      title: Text('$freeCredits free credits',
          style:
              TextStyle(fontSize: fontSizeMedium, fontWeight: FontWeight.bold)),
      subtitle: Text(
        canClaim
            ? 'Tap to get them, once every ${delay.inDays} days'
            : 'Already claimed, next ones on ${formatDate(nextClaim)}',
        style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall),
      ),
      shape: shapePersoRoundedBorder(canClaim ? Colors.green : Colors.grey),
      onTap: () async {
        final bool isOK = await operationInDB(
          context,
          'FUNCTION',
          'users_claim_free_credits',
          data: {},
          messageSuccess: '$freeCredits credits added to your account !',
        );
        if (!context.mounted) return;
        if (isOK) Navigator.of(context).pop(); // Close the dialog
      },
    );
  }
}
