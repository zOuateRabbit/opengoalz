import 'dart:math';

import 'package:flutter/material.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/playerPosition.dart';
import 'package:opengoalz/models/teamcomp/teamComp.dart';
import 'package:opengoalz/models/teamcomp/teamCompPlayerCard.dart';
import 'package:opengoalz/postgresql_requests.dart';
import 'package:flutter_svg/flutter_svg.dart';

class TeamCompTab extends StatefulWidget {
  final TeamComp? teamcomp;

  const TeamCompTab({super.key, required this.teamcomp});

  @override
  _TeamCompTabState createState() => _TeamCompTabState();
}

class _TeamCompTabState extends State<TeamCompTab> {
  @override
  Widget build(BuildContext context) {
    double width =
        (min(MediaQuery.of(context).size.width, maxWidth) ~/ 6).toDouble();

    if (widget.teamcomp == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(iconBug, color: Colors.red, size: iconSizeLarge),
            formSpacer12,
            Text(
              'No teamcomp selected',
              style: TextStyle(
                color: Colors.red,
                fontSize: fontSizeLarge,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      );
    }
    TeamComp selectedTeamcomp = widget.teamcomp!;

    return Container(
      decoration: BoxDecoration(
        border: Border.all(
          color: Colors.blueGrey,
          width: 1.0, // Set border width
        ),
      ),
      width: width,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            /// Display errors if any
            if (selectedTeamcomp.errors != null &&
                selectedTeamcomp.errors!.isNotEmpty)
              ListTile(
                shape: shapePersoRoundedBorder(Colors.red),
                // leading: Icon(iconBug, color: Colors.red, size: iconSizeMedium),
                title: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: selectedTeamcomp.errors!.map((error) {
                    return ListTile(
                      leading: Icon(iconBug, color: Colors.red),
                      title: Text(error,
                          style: TextStyle(
                              color: Colors.red, fontSize: fontSizeMedium)),
                    );
                  }).toList(),
                ),
              ),

            /// If the game is not played yet, the user can clean the teamcomp or apply a default teamcomp
            ListTile(
              shape: shapePersoRoundedBorder(),
              title: Text(selectedTeamcomp.name,
                  style: TextStyle(fontSize: fontSizeMedium)),
              leading: Icon(
                iconTeamComp,
                color: Colors.green,
                size: iconSizeMedium,
              ),
              subtitle: selectedTeamcomp.description.isEmpty
                  ? null
                  : Text(selectedTeamcomp.description,
                      style: styleItalicBlueGrey.copyWith(
                          fontSize: fontSizeSmall)),
              trailing: selectedTeamcomp.isPlayed
                  ? null
                  : Tooltip(
                      message: 'More line-up options',
                      child: IconButton(
                          icon: Icon(Icons.more_vert, color: Colors.green),
                          onPressed: () {
                            showModalBottomSheet(
                              context: context,
                              builder: (BuildContext context) {
                                return SingleChildScrollView(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      /// Rewrite small notes for players based on position
                                      ListTile(
                                        leading: Icon(
                                          Icons.edit_note,
                                          color: Colors.orange,
                                          size: iconSizeMedium,
                                        ),
                                        shape: shapePersoRoundedBorder(
                                            Colors.orange),
                                        title: Text('Edit notes'),
                                        subtitle: Text(
                                            'Edit notes for players based on their position',
                                            style: styleItalicBlueGrey),
                                        onTap: () async {
                                          await selectedTeamcomp
                                              .updatePlayerNotesToDefaultBasedOnPos(
                                                  context,
                                                  updateSmallNotes: true);
                                        },
                                        trailing: IconButton(
                                          tooltip: 'Update shirts numbers too',
                                          icon: Icon(iconShirt,
                                              color: Colors.orange),
                                          onPressed: () async {
                                            await selectedTeamcomp
                                                .updatePlayerNotesToDefaultBasedOnPos(
                                                    context,
                                                    updateSmallNotes: true,
                                                    updateShirtNumber: true);
                                          },
                                        ),
                                      ),

                                      /// Rewrite small notes for players based on position
                                      ListTile(
                                        leading: Icon(
                                          iconShirt,
                                          color: Colors.orange,
                                          size: iconSizeMedium,
                                        ),
                                        shape: shapePersoRoundedBorder(
                                            Colors.orange),
                                        title: Text('Update shirt number'),
                                        subtitle: Text(
                                            'Update shirt number for players based on their position',
                                            style: styleItalicBlueGrey),
                                        onTap: () async {
                                          await selectedTeamcomp
                                              .updatePlayerNotesToDefaultBasedOnPos(
                                                  context,
                                                  updateShirtNumber: true);
                                        },
                                        trailing: IconButton(
                                          tooltip: 'Update small notes too',
                                          icon: Icon(Icons.edit_note,
                                              color: Colors.orange),
                                          onPressed: () async {
                                            await selectedTeamcomp
                                                .updatePlayerNotesToDefaultBasedOnPos(
                                                    context,
                                                    updateSmallNotes: true,
                                                    updateShirtNumber: true);
                                          },
                                        ),
                                      ),

                                      /// Remove all players from the teamcomp
                                      ListTile(
                                        leading: Icon(
                                          Icons.delete,
                                          color: Colors.red,
                                        ),
                                        shape:
                                            shapePersoRoundedBorder(Colors.red),
                                        title: Text('Remove all'),
                                        subtitle: Text(
                                            'Remove all players from the line-up',
                                            style: styleItalicBlueGrey),
                                        onTap: () async {
                                          bool confirm = await context
                                              .showConfirmationDialog(
                                                  'Are you sure you want to remove all players from the line-up?');

                                          if (!confirm) return;
                                          if (!context.mounted) return;
                                          await operationInDB(
                                            context,
                                            'FUNCTION',
                                            'teamcomp_copy_previous',
                                            data: {
                                              'inp_id_teamcomp':
                                                  selectedTeamcomp.id,
                                              'inp_season_number': -999
                                            },
                                            messageSuccess:
                                                'The line-up has successfully been cleaned',
                                          ); // Use index to modify id

                                          if (!context.mounted) return;
                                          Navigator.pop(context);
                                        },
                                      ),

                                      ...List.generate(7, (index) {
                                        return ListTile(
                                          leading: Icon(Icons.save),
                                          shape: shapePersoRoundedBorder(),
                                          title: Text(
                                              'Apply default ${index + 1} teamcomp'),
                                          subtitle: Text(
                                              'Apply the default ${index + 1} teamcomp to this line-up',
                                              style: styleItalicBlueGrey),
                                          onTap: () async {
                                            bool confirm = await context
                                                .showConfirmationDialog(
                                                    'Are you sure you want to apply the default ${index + 1} teamcomp to this line-up ?');

                                            if (!confirm) return;
                                            if (!context.mounted) return;
                                            await operationInDB(
                                              context,
                                              'FUNCTION',
                                              'teamcomp_copy_previous',
                                              data: {
                                                'inp_id_teamcomp':
                                                    selectedTeamcomp.id,
                                                'inp_week_number': index + 1
                                              },
                                              messageSuccess:
                                                  'The line-up has successfully been applied',
                                            ); // Use index to modify id
                                            if (!context.mounted) return;
                                            Navigator.pop(context);
                                          },
                                        );
                                      }),
                                    ],
                                  ),
                                );
                              },
                            );
                          }),
                    ),
              onTap: selectedTeamcomp.isPlayed
                  ? null
                  : () => showDialog(
                        context: context,
                        builder: (context) =>
                            _RenameTeamCompDialog(teamcomp: selectedTeamcomp),
                      ),
            ),
            formSpacer12, // Add spacing between rows
            _getStartingTeam(context, selectedTeamcomp, width),
            formSpacer12, // Add spacing between rows
            _getSubstitutes(context, selectedTeamcomp, width)
          ],
        ),
      ),
    );
  }

  Widget _getStartingTeam(
      BuildContext context, TeamComp selectedTeamcomp, double width) {
    return Stack(
      children: [
        Center(
          child: SvgPicture.asset(
            'assets/images/Football_field_half++.svg',
            width: 6 * width,
          ),
        ),
        Positioned(
          top: 0.05 * width, // 1/8th from the top
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              SizedBox(width: width),
              ...selectedTeamcomp.playersWithPosition
                  .where((PlayerWithPosition playerWithPosition) =>
                      playerWithPosition.type == 'Attack')
                  .map((PlayerWithPosition playerWithPosition) => Padding(
                        padding: EdgeInsets.symmetric(horizontal: width / 12),
                        child: TeamCompPlayerCard(
                          context: context,
                          width: width,
                          playerWithPosition: playerWithPosition,
                          teamComp: selectedTeamcomp,
                        ),
                      )),
              SizedBox(width: width),
            ],
          ),
        ),
        Positioned(
          top: 1.5 * width, // 1/4th from the top
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: selectedTeamcomp.playersWithPosition
                .where((PlayerWithPosition playerWithPosition) =>
                    playerWithPosition.type == 'Midfield')
                .map((PlayerWithPosition playerWithPosition) => Padding(
                      padding: EdgeInsets.symmetric(horizontal: width / 12),
                      child: TeamCompPlayerCard(
                        context: context,
                        width: width,
                        playerWithPosition: playerWithPosition,
                        teamComp: selectedTeamcomp,
                      ),
                    ))
                .toList(),
          ),
        ),
        Positioned(
          top: 3 * width, // 2.5th from the top
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: selectedTeamcomp.playersWithPosition
                .where((PlayerWithPosition playerWithPosition) =>
                    playerWithPosition.type == 'Defense')
                .map((PlayerWithPosition playerWithPosition) => Padding(
                      padding: EdgeInsets.symmetric(horizontal: width / 12),
                      child: TeamCompPlayerCard(
                        context: context,
                        width: width,
                        playerWithPosition: playerWithPosition,
                        teamComp: selectedTeamcomp,
                      ),
                    ))
                .toList(),
          ),
        ),
        Positioned(
          top: 4.2 * width, // 1.5th from the top
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: selectedTeamcomp.playersWithPosition
                .where((PlayerWithPosition playerWithPosition) =>
                    playerWithPosition.type == 'Keeper')
                .map((PlayerWithPosition playerWithPosition) => Padding(
                      padding: EdgeInsets.symmetric(horizontal: width / 12),
                      child: TeamCompPlayerCard(
                        context: context,
                        width: width,
                        playerWithPosition: playerWithPosition,
                        teamComp: selectedTeamcomp,
                      ),
                    ))
                .toList(),
          ),
        ),
      ],
    );
  }

  Widget _getSubstitutes(
      BuildContext context, TeamComp selectedTeamcomp, double width) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Column(
              children: [
                Text('Substitutes',
                    style: TextStyle(
                        fontSize: fontSizeMedium, fontWeight: FontWeight.bold)),
                Icon(Icons.weekend, size: iconSizeLarge),
              ],
            ),
            SizedBox(width: 6.0),
            TeamCompPlayerCard(
                context: context,
                width: width,
                playerWithPosition:
                    selectedTeamcomp.getPlayerMapByName('Sub 1'),
                teamComp: selectedTeamcomp),
            TeamCompPlayerCard(
                context: context,
                width: width,
                playerWithPosition:
                    selectedTeamcomp.getPlayerMapByName('Sub 2'),
                teamComp: selectedTeamcomp),
            TeamCompPlayerCard(
                context: context,
                width: width,
                playerWithPosition:
                    selectedTeamcomp.getPlayerMapByName('Sub 3'),
                teamComp: selectedTeamcomp),
          ],
        ),
        const SizedBox(height: 16.0), // Add spacing between rows
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TeamCompPlayerCard(
                context: context,
                width: width,
                playerWithPosition:
                    selectedTeamcomp.getPlayerMapByName('Sub 4'),
                teamComp: selectedTeamcomp),
            TeamCompPlayerCard(
                context: context,
                width: width,
                playerWithPosition:
                    selectedTeamcomp.getPlayerMapByName('Sub 5'),
                teamComp: selectedTeamcomp),
            TeamCompPlayerCard(
                context: context,
                width: width,
                playerWithPosition:
                    selectedTeamcomp.getPlayerMapByName('Sub 6'),
                teamComp: selectedTeamcomp),
            TeamCompPlayerCard(
                context: context,
                width: width,
                playerWithPosition:
                    selectedTeamcomp.getPlayerMapByName('Sub 7'),
                teamComp: selectedTeamcomp),
          ],
        ),
      ],
    );
  }
}

/// Changes the name and the description of a line-up
class _RenameTeamCompDialog extends StatefulWidget {
  const _RenameTeamCompDialog({required this.teamcomp});

  final TeamComp teamcomp;

  @override
  State<_RenameTeamCompDialog> createState() => _RenameTeamCompDialogState();
}

class _RenameTeamCompDialogState extends State<_RenameTeamCompDialog> {
  late final _nameController =
      TextEditingController(text: widget.teamcomp.name);
  late final _descriptionController =
      TextEditingController(text: widget.teamcomp.description);

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    final isOk = await operationInDB(context, 'UPDATE', 'games_teamcomp',
        data: {
          'name': name,
          'description': _descriptionController.text.trim(),
        },
        matchCriteria: {'id': widget.teamcomp.id},
        messageSuccess: 'The line-up is updated');
    if (isOk && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Name of the line-up'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          formSpacer6,
          TextField(
            controller: _descriptionController,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: persoCancelRow(),
        ),
        TextButton(
          onPressed: _nameController.text.trim().isEmpty ? null : _submit,
          child: persoValidRow('Save'),
        ),
      ],
    );
  }
}
