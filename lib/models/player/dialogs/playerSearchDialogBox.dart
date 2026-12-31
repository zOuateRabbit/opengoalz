import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/models/country.dart';
import 'package:opengoalz/models/player/services/player_service.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/models/multiverse/multiverse.dart';
import 'package:opengoalz/pages/countriesSelection_page.dart';
import 'package:opengoalz/pages/multiverse_page.dart';

class playerSearchDialogBox extends StatefulWidget {
  final PlayerSearchCriterias inputPlayerSearchCriterias;
  const playerSearchDialogBox(
      {super.key, required this.inputPlayerSearchCriterias});
  @override
  _playerSearchDialogBoxState createState() => _playerSearchDialogBoxState();
}

class _playerSearchDialogBoxState extends State<playerSearchDialogBox> {
  /// A copy: the page keeps its own criterias until the search
  late final PlayerSearchCriterias playerSearchCriterias =
      widget.inputPlayerSearchCriterias.copy();
  final _playerService = PlayerService();
  late Future<int> _numberPlayers;
  Timer? _countTimer;

  @override
  void initState() {
    super.initState();
    _countPlayers();

    if (playerSearchCriterias.multiverse == null) {
      playerSearchCriterias.setDefaultMultiverse(context).then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _countTimer?.cancel();
    super.dispose();
  }

  // Not an arrow function: setState refuses what returns a Future
  void _countPlayers() {
    _numberPlayers = _playerService.countPlayers(playerSearchCriterias);
  }

  Future<String?> _askName(String title) {
    return showDialog<String>(
      context: context,
      builder: (context) {
        var name = '';
        return AlertDialog(
          title: Text('$title contains'),
          content: TextField(
            autofocus: true,
            onChanged: (value) => name = value,
            onSubmitted: (value) => Navigator.of(context).pop(value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: persoCancelRow(),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(name),
              child: persoValidRow('Ok'),
            ),
          ],
        );
      },
    );
  }

  /// Search on a part of a name
  Widget _nameTile(
      String title, String? name, void Function(String? name) onChanged) {
    return ListTile(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
        side: BorderSide(
            color: name == null ? Colors.orange : Colors.green, width: 2.0),
      ),
      title: ElevatedButton(
        onPressed: () async {
          final newName = (await _askName(title))?.trim();
          if (newName == null || newName.isEmpty || !mounted) return;
          setState(() => onChanged(newName));
        },
        child: persoRowWithIcon(Icons.person,
            name == null ? '$title contains' : '$title contains $name',
            color: Colors.green),
      ),
      trailing: name == null
          ? null
          : IconButton(
              tooltip: 'Remove this criterion',
              onPressed: () => setState(() => onChanged(null)),
              icon: Icon(Icons.delete_forever, color: Colors.red),
            ),
    );
  }

  /// The criterias changed: counts the players again, once they stop changing
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _countTimer?.cancel();
    _countTimer = Timer(
        const Duration(milliseconds: 400), () => super.setState(_countPlayers));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
      return AlertDialog(
        title:
            Text('Search players', style: TextStyle(fontSize: fontSizeLarge)),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth,
              minWidth: min(constraints.maxWidth * 0.8, maxWidth * 0.8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                /// Select the multiverse
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                    side: BorderSide(
                        color: playerSearchCriterias.multiverse == null
                            ? Colors.red
                            : Colors.green,
                        width: 2.0),
                  ),
                  title: ElevatedButton(
                    onPressed: () async {
                      final multiverse = await Navigator.push<Multiverse>(
                        context,
                        MultiversePage.route(
                          1,
                          isReturningMultiverse: true,
                        ),
                      );
                      // Back without a choice: keeps the previous one
                      if (multiverse == null || !mounted) return;
                      setState(() {
                        playerSearchCriterias.multiverse = multiverse;

                        playerSearchCriterias.updateAgeAndBirthDate(true);
                        playerSearchCriterias.updateAgeAndBirthDate(false);
                      });
                    },
                    child: playerSearchCriterias.multiverse == null
                        ? persoRowWithIcon(iconError, 'Select a multiverse',
                            color: Colors.red)
                        : persoValidRow(playerSearchCriterias.multiverse!.name),
                  ),
                  trailing: playerSearchCriterias.multiverse == null
                      ? null
                      : IconButton(
                          tooltip: 'Reset the selected multiverse',
                          onPressed: () {
                            setState(() {
                              playerSearchCriterias.multiverse = null;
                            });
                          },
                          icon: Icon(Icons.delete_forever, color: Colors.red),
                        ),
                ),

                /// Select the country
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                    side: BorderSide(
                        color: playerSearchCriterias.countries.isEmpty
                            ? Colors.orange
                            : Colors.green,
                        width: 2.0),
                  ),
                  title: ElevatedButton(
                    onPressed: () async {
                      // Filter the stats to include only those that are null
                      final country = await Navigator.push<Country>(
                        context,
                        CountriesSelectionPage.route(),
                      );
                      if (country != null) {
                        setState(() {
                          playerSearchCriterias.countries.add(country);
                        });
                      }
                    },
                    child: persoRowWithIcon(
                        iconCountries,
                        playerSearchCriterias.countries.isEmpty
                            ? 'Select a country'
                            : 'Add a country',
                        color: Colors.green),
                  ),
                  subtitle: Column(
                    children: [
                      if (playerSearchCriterias.countries.isNotEmpty)
                        formSpacer3,
                      ...playerSearchCriterias.countries.map((Country country) {
                        return Column(
                          children: [
                            ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.0),
                                side:
                                    BorderSide(color: Colors.green, width: 1.0),
                              ),
                              title: Text(country.name,
                                  style: TextStyle(fontSize: fontSizeSmall)),
                              trailing: IconButton(
                                tooltip:
                                    'Remove ${country.name} from the search criteria',
                                onPressed: () {
                                  setState(() {
                                    playerSearchCriterias.countries
                                        .remove(country);
                                  });
                                },
                                icon: Icon(Icons.delete_forever,
                                    color: Colors.red),
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),

                /// Select the player status
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                    side: BorderSide(color: Colors.green, width: 2.0),
                  ),
                  title: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(Icons.signpost, color: Colors.green),
                      formSpacer6,
                      Text('Player Status',
                          style: TextStyle(fontSize: fontSizeMedium)),
                    ],
                  ),
                  subtitle: Column(
                    children: [
                      /// Player is on transfer list
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.0),
                          side: BorderSide(
                              color: playerSearchCriterias.onTransferList
                                  ? Colors.green
                                  : Colors.orange,
                              width: 1.0),
                        ),
                        title: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Icon(iconTransfers, color: Colors.green),
                            formSpacer6,
                            Text('On Transfer List',
                                style: TextStyle(fontSize: fontSizeSmall)),
                          ],
                        ),
                        trailing: Switch(
                          value: playerSearchCriterias.onTransferList,
                          onChanged: (bool value) {
                            setState(() {
                              playerSearchCriterias.onTransferList = value;
                            });
                          },
                        ),
                      ),

                      /// Player is retired
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.0),
                          side: BorderSide(color: Colors.green, width: 1.0),
                        ),
                        title: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Icon(iconRetired,
                                color: playerSearchCriterias.retired == true
                                    ? Colors.green
                                    : Colors.orange),
                            formSpacer6,
                            Text('Retired',
                                style: TextStyle(fontSize: fontSizeSmall)),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: SegmentedButton<int>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(value: 0, label: Text('Any')),
                              ButtonSegment(value: 1, label: Text('Yes')),
                              ButtonSegment(value: 2, label: Text('No')),
                            ],
                            selected: {
                              switch (playerSearchCriterias.retired) {
                                null => 0,
                                true => 1,
                                false => 2,
                              }
                            },
                            onSelectionChanged: (selected) => setState(() =>
                                playerSearchCriterias
                                    .setRetired(switch (selected.single) {
                                  0 => null,
                                  1 => true,
                                  _ => false,
                                })),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                /// Select the age range
                playerSearchCriterias.ageSelector(context, setState),

                _nameTile('First name', playerSearchCriterias.firstName,
                    (name) => playerSearchCriterias.firstName = name),
                _nameTile('Last name', playerSearchCriterias.lastName,
                    (name) => playerSearchCriterias.lastName = name),

                /// Select the stats
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                    side: BorderSide(color: Colors.green, width: 2.0),
                  ),
                  title: ElevatedButton(
                    onPressed: () async {
                      // Filter the stats to include only those that are null
                      List<String> availableStats = playerSearchCriterias
                          .stats.entries
                          .where((entry) => entry.value == null)
                          .map((entry) => entry.key)
                          .toList();

                      String? selectedStat = await showDialog<String>(
                        context: context,
                        builder: (BuildContext context) {
                          return AlertDialog(
                            title: Text('Select Stats'),
                            content: SingleChildScrollView(
                              child: ListBody(
                                children: availableStats.map((String stat) {
                                  return ListTile(
                                    title: Text(
                                        stat.substring(0, 1).toUpperCase() +
                                            stat.substring(1)),
                                    onTap: () {
                                      Navigator.of(context).pop(stat);
                                    },
                                  );
                                }).toList(),
                              ),
                            ),
                          );
                        },
                      );

                      if (selectedStat != null &&
                          playerSearchCriterias.stats[selectedStat] == null) {
                        setState(() {
                          playerSearchCriterias.stats[selectedStat] =
                              RangeValues(0, 100);
                        });
                      }
                    },
                    child: persoRowWithIcon(iconStats, 'Select stats',
                        color: Colors.green),
                  ),
                  subtitle: Column(
                    children: [
                      ...playerSearchCriterias.stats.entries
                          .where((entry) => entry.value != null)
                          .map((entry) {
                        return Column(
                          children: [
                            ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.0),
                                side:
                                    BorderSide(color: Colors.green, width: 1.0),
                              ),
                              title: Text(
                                  '${entry.key[0].toUpperCase()}${entry.key.substring(1)} [${entry.value!.start} - ${entry.value!.end}]',
                                  style: TextStyle(fontSize: fontSizeSmall)),
                              subtitle: RangeSlider(
                                values: entry.value!,
                                min: 0,
                                max: 100,
                                divisions: 200,
                                labels: RangeLabels(
                                  entry.value!.start.toString(),
                                  entry.value!.end.toString(),
                                ),
                                onChanged: (RangeValues values) {
                                  setState(() {
                                    playerSearchCriterias.stats[entry.key] =
                                        RangeValues(
                                            (values.start * 10).round() / 10,
                                            (values.end * 10).round() / 10);
                                  });
                                },
                              ),
                              trailing: IconButton(
                                tooltip:
                                    'Remove the ${entry.key.toUpperCase()} criteria',
                                onPressed: () {
                                  setState(() {
                                    playerSearchCriterias.stats[entry.key] =
                                        null;
                                  });
                                },
                                icon: Icon(Icons.delete_forever,
                                    color: Colors.red),
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: persoCancelRow(),
          ),
          FutureBuilder<int>(
            future: _numberPlayers,
            builder: (context, snapshot) {
              return TextButton(
                onPressed: () {
                  // Check if all the required fields are filled
                  if (playerSearchCriterias.multiverse == null) {
                    context.showSnackBarError(
                        'No multiverse selected, cannot search players');
                    return;
                  }

                  Navigator.of(context).pop(playerSearchCriterias);
                },
                child: snapshot.hasError
                    ? persoRowWithIcon(iconError, 'Search', color: Colors.red)
                    : persoRowWithIcon(
                        Icons.person_search,
                        // While counting: no number rather than an old one
                        snapshot.connectionState == ConnectionState.waiting
                            ? 'Search ...'
                            : 'Search (${snapshot.data})',
                        color: Colors.green),
              );
            },
          ),
        ],
      );
    });
  }
}
