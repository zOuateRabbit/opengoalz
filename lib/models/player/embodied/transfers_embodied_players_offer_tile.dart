import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/club/others/getClubNameWidget.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/dialogs/transfers_embodied_players_offer_dialog_column.dart';
import 'package:opengoalz/models/player/embodied/transfers_embodied_players_offer.dart';
import 'package:opengoalz/postgresql_requests.dart';
import 'package:opengoalz/widgets/perso_alert_dialog_box.dart';

String _offerDate(TransfersEmbodiedPlayersOffer offer) {
  if (offer.isAccepted == null) return 'Made on ${formatDate(offer.createdAt)}';
  final date = offer.dateHandled;
  return '${offer.isAccepted! ? 'Accepted' : 'Refused'}'
      '${date == null ? '' : ' on ${formatDate(date)}'}';
}

Widget transfersEmbodiedPlayersOfferTile(BuildContext context, Player player,
    TransfersEmbodiedPlayersOffer offer, bool isHandled) {
  return ListTile(
    leading: Icon(Icons.account_balance_wallet,
        color: isHandled ? Colors.grey : Colors.green, size: iconSizeMedium),
    title: ClubNameClickable(idClub: offer.idClub),
    subtitle: Text.rich(
      TextSpan(children: [
        const TextSpan(text: 'Offers '),
        TextSpan(
          text: persoFormatCurrency(offer.expensesOffered),
          style:
              const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
        ),
        const TextSpan(text: ' per week\n'),
        TextSpan(text: _offerDate(offer), style: styleItalicBlueGrey),
      ]),
      style: TextStyle(
          fontSize: fontSizeSmall,
          color: Theme.of(context).colorScheme.onSurface),
    ),
    shape: shapePersoRoundedBorder(),
    onTap: () => showDialog(
      context: context,
      builder: (context) => persoAlertDialogWithConstrainedContent(
        title: Wrap(
          spacing: 6,
          children: [
            const Text('Offer from'),
            ClubNameClickable(idClub: offer.idClub),
          ],
        ),
        content: TransfersEmbodiedPlayersOfferColumn(
          player: player,
          offer: offer,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: isHandled
                ? persoRowWithIcon(Icons.close, 'Close')
                : persoRowWithIcon(Icons.share_arrival_time, 'Decide later'),
          ),
          if (!isHandled) ...[
            TextButton(
              onPressed: () => _answerOffer(context, offer, isAccepted: false),
              child:
                  persoRowWithIcon(Icons.cancel, 'Refuse', color: Colors.red),
            ),
            Tooltip(
              message: player.idClub == null
                  ? ''
                  : 'You have to leave your current club before accepting an offer',
              child: TextButton(
                onPressed: player.idClub == null
                    ? () => _answerOffer(context, offer, isAccepted: true)
                    : null,
                child: persoValidRow('Accept'),
              ),
            ),
          ],
        ],
      ),
    ),
    trailing: Tooltip(
      message: isHandled
          ? (offer.isAccepted == true ? 'Offer accepted' : 'Offer refused')
          : 'Pending decision',
      child: Icon(
        isHandled
            ? (offer.isAccepted == true ? Icons.check_circle : Icons.cancel)
            : Icons.hourglass_top,
        color: isHandled
            ? (offer.isAccepted == true ? Colors.green : Colors.red)
            : Colors.orange,
        size: iconSizeMedium,
      ),
    ),
  );
}

/// Accepts or refuses an offer, then closes its dialog.
/// [operationInDB] already shows the errors
Future<void> _answerOffer(
    BuildContext context, TransfersEmbodiedPlayersOffer offer,
    {required bool isAccepted}) async {
  final bool isOK = await operationInDB(
    context,
    'UPDATE',
    'transfers_embodied_players_offers',
    data: {'is_accepted': isAccepted},
    matchCriteria: {'id': offer.id},
    messageSuccess: isAccepted
        ? 'Offer accepted, the paperwork is in progress!'
        : 'Offer refused',
  );
  if (isOK && context.mounted) Navigator.of(context).pop();
}
