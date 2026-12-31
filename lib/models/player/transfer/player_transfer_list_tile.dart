import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/club/others/getClubNameWidget.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/dialogs/playerTransferBidDialogBox.dart';
import 'package:opengoalz/widgets/tickingTime.dart';

class PlayerTransferTile extends StatelessWidget {
  final Player player;

  const PlayerTransferTile({super.key, required this.player});

  @override
  Widget build(BuildContext context) {
    // Choose tile builder based on player.userName presence
    return ListTile(
      shape: shapePersoRoundedBorder(),
      leading: Icon(
        iconTransfers,
        size: iconSizeMedium,
        color: Colors.green,
      ),
      title: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (player.transferBids.isEmpty)
            Text(
              'Starting price: ',
              style: TextStyle(fontSize: fontSizeMedium),
            ),
          if (player.transferBids.isNotEmpty)
            // The bids are sorted by date: the last one is the highest
            ClubNameClickable(idClub: player.transferBids.last.idClub),
          formSpacer6,
          Text(
            player.transferPrice != null
                ? persoFormatCurrency(player.transferPrice!.abs())
                : 'Price not available',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.green,
              fontSize: fontSizeMedium,
            ),
          ),
        ],
      ),
      subtitle: tickingTimeWidget(player.dateBidEnd!),
      onTap: () {
        showDialog(
          context: context,
          builder: (BuildContext context) {
            return PlayerTransferBidDialogBox(idPlayer: player.id);
          },
        );
      },
    );
  }
}
