import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/pages/players_page.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';

class GameEvent {
  Player? player;
  Player? player2;
  Player? player3;
  String description = 'Unknown event';

  final int id;
  final DateTime createdAt;
  final int idGame;
  final String eventType;
  final int idEventType;
  final int? idPlayer;
  final int idClub;
  final int gameMinute;
  final DateTime? dateEvent;
  final int gamePeriod;
  final int? idPlayer2;
  final int? idPlayer3;

  GameEvent({
    required this.id,
    required this.createdAt,
    required this.idGame,
    required this.eventType,
    required this.idEventType,
    this.idPlayer,
    required this.idClub,
    required this.gameMinute,
    this.dateEvent,
    required this.gamePeriod,
    this.idPlayer2,
    this.idPlayer3,
  });

  factory GameEvent.fromMap(Map<String, dynamic> map) {
    return GameEvent(
      id: map['id'],
      createdAt: DateTime.parse(map['created_at']).toLocal(),
      idGame: map['id_game'],
      eventType: map['event_type'],
      idEventType: map['id_event_type'],
      idPlayer: map['id_player'],
      idClub: map['id_club'],
      gameMinute: map['game_minute'],
      dateEvent: map['date_event'] != null
          ? DateTime.parse(map['date_event']).toLocal()
          : null,
      gamePeriod: map['game_period'],
      idPlayer2: map['id_player2'],
      idPlayer3: map['id_player3'],
    );
  }

  Widget getMinuteIcon() {
    return Text(
      '${gameMinute.toString()}\'',
      // '120+12\'',
      style: TextStyle(fontWeight: FontWeight.bold),
    );
  }

  String getMinute() {
    String minute = 'ERROR when trying to write the game minute';
    if (gamePeriod == 1) {
      if (gameMinute < 45) {
        minute = gameMinute.toString();
      } else {
        minute = '45+${gameMinute - 45}';
      }
    } else if (gamePeriod == 2) {
      if (gameMinute < 90) {
        minute = gameMinute.toString();
      } else {
        minute = '90+${gameMinute - 90}';
      }
    } else if (gamePeriod == 3) {
      if (gameMinute < 105) {
        minute = gameMinute.toString();
      } else {
        minute = '105+${gameMinute - 105}';
      }
    } else if (gamePeriod == 4) {
      if (gameMinute < 120) {
        minute = gameMinute.toString();
      } else {
        minute = '120+${gameMinute - 120}';
      }
    }
    return '$minute\'';
  }

  Widget getEventPresentation(BuildContext context) {
    switch (eventType.toUpperCase()) {
      case 'GOAL':
        return _playerRow(context, Icons.sports_soccer_rounded, Colors.green);
      case 'INJURY':
        return _playerRow(context, Icons.medical_services, Colors.red);
      case 'YELLOW CARD':
        return _playerRow(context, Icons.turned_in, Colors.amber);
      case 'OPPORTUNITY':
        return _playerRow(context, Icons.local_fire_department, Colors.red);
      case 'SUBSTITUTION':
        return _playerRow(context, Icons.swap_horiz, null);
      case 'GAME START':
        return _text('The referee blows the whistle, let the game begin !');
      case 'HALF TIME':
        return _text('The referee blows the whistle, first half is over !');
      case 'GAME END':
        return _text('The referee blows the whistle, game is over !');
      case 'ORDER ERROR':
        return _text(
            'The order of the manager doesn\'t make sense and was ignored');
      default:
        return _text('Unknown event');
    }
  }

  Widget _text(String text) => Text(text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: fontSizeSmall));

  Widget _playerRow(BuildContext context, IconData icon, Color? color) {
    final Player? player = this.player;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: iconSizeSmall),
        formSpacer3,
        Flexible(
          child: player == null
              ? _text('Unknown player')
              : InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PlayersPage(
                        playerSearchCriterias:
                            PlayerSearchCriterias(idPlayer: [player.id]),
                      ),
                    ),
                  ),
                  child: Text(
                    '${player.firstName} ${player.lastName.toUpperCase()}',
                    // Blue: it can be clicked
                    style:
                        TextStyle(color: Colors.blue, fontSize: fontSizeSmall),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
        ),
      ],
    );
  }

  String getEventDescription(BuildContext context) {
    return description
        .replaceAll(
            '{player1}',
            player == null
                ? '[Unknown player]'
                : '{idPlayer:${player!.id},${player!.firstName} ${player!.lastName.toUpperCase()}}')
        .replaceAll(
            '{player2}',
            player2 == null
                ? '[Unknown player]'
                : '{idPlayer:${player2!.id},${player2!.firstName} ${player2!.lastName.toUpperCase()}}')
        .replaceAll(
            '{player3}',
            player3 == null
                ? '[Unknown player]'
                : '{idPlayer:${player3!.id},${player3!.firstName} ${player3!.lastName.toUpperCase()}}');
  }
}
