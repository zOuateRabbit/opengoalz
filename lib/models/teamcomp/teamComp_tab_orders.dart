part of 'teamComp.dart';

extension TabOrders on TeamComp {
  Widget getOrdersWidget(BuildContext context) {
    if (subs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            isPlayed
                ? 'No orders for this game'
                : 'No orders. To replace a player during the game, tap on them in the line-up.\n'
                    'Up to 5 substitutions are made per game.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: subs.length,
      itemBuilder: (context, index) => _getOrderTile(context, subs[index]),
    );
  }

  Widget _getOrderTile(BuildContext context, GameSub sub) {
    return ListTile(
      shape: shapePersoRoundedBorder(),
      leading: CircleAvatar(
        backgroundColor: Colors.blueGrey,
        child: sub.minute == null
            ? const Icon(Icons.all_inclusive)
            : Text('${sub.minute}\'',
                style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _getOrderPlayer(sub.idPlayerIn, isIn: true),
          _getOrderPlayer(sub.idPlayerOut, isIn: false),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('If: ${GameSub.describeCondition(sub.condition)}'),
          if (isPlayed && sub.minuteReal == null)
            Text(
              sub.error ?? 'Not played: the minute or the score never came',
              style: const TextStyle(color: Colors.red),
            ),
        ],
      ),
      trailing: _getOrderTrailing(context, sub),
    );
  }

  Widget _getOrderPlayer(int idPlayer, {required bool isIn}) {
    final Player? player = playersWithPosition
        .firstWhereOrNull((position) => position.id == idPlayer)
        ?.player;
    return Row(
      children: [
        Icon(isIn ? Icons.arrow_upward : Icons.arrow_downward,
            color: isIn ? Colors.green : Colors.red),
        Expanded(
          child: player == null
              ? const Text('Not in the line-up anymore')
              : PlayerNameTooltip(player: player, isSurname: true),
        ),
      ],
    );
  }

  Widget _getOrderTrailing(BuildContext context, GameSub sub) {
    if (!isPlayed) {
      return IconButton(
        tooltip: 'Delete the order',
        icon: const Icon(Icons.delete),
        onPressed: () => operationInDB(context, 'DELETE', 'game_orders',
            matchCriteria: {'id': sub.id},
            messageSuccess: 'The order has been successfully deleted'),
      );
    }
    if (sub.minuteReal == null) {
      return const Icon(Icons.cancel, color: Colors.red);
    }
    return CircleAvatar(
      backgroundColor: Colors.green,
      child: Text('${sub.minuteReal}\''),
    );
  }
}
