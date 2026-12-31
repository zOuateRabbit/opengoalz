import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/club/others/clubHelper.dart';
import 'package:opengoalz/models/country.dart';
import 'package:opengoalz/models/country_service.dart';
import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/multiverse/multiverse.dart';
import 'package:opengoalz/models/multiverse/multiverseWidgets.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/pages/countriesSelection_page.dart';
import 'package:opengoalz/pages/country/country_players_tab.dart';
import 'package:opengoalz/pages/multiverse_page.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/country_tile.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'package:opengoalz/widgets/error_with_back_button.dart';

import '../../models/club/class/club_widgets.dart';

class CountryPage extends StatefulWidget {
  final int idCountry;
  final int? idMultiverse; // Add this parameter

  const CountryPage({super.key, required this.idCountry, this.idMultiverse});

  static Route<Country> route(int idCountry, {int? idMultiverse}) {
    return MaterialPageRoute(
      builder: (context) =>
          CountryPage(idCountry: idCountry, idMultiverse: idMultiverse),
    );
  }

  @override
  State<CountryPage> createState() => _CountryPageState();
}

class _CountryPageState extends State<CountryPage>
    with SingleTickerProviderStateMixin {
  late Future<Country> _country;
  late TabController _tabController; // Add TabController
  Multiverse? _selectedMultiverse; // Add the multiverse
  Country? _selectedCountry; // Add the selected country

  @override
  void initState() {
    super.initState();

    _tabController =
        TabController(length: 3, vsync: this); // Initialize TabController

    setMultiverse(widget.idMultiverse); // Initialize _idMultiverse

    fetchCountry(widget.idCountry); // Fetch the country
  }

  void fetchCountry(int idCountry) {
    _country = countryService.fetchCountryPage(idCountry,
        Provider.of<UserSessionProvider>(context, listen: false).user);
  }

  Future<void> setMultiverse(int? idMultiverse) async {
    if (idMultiverse == null) {
      _selectedMultiverse = null;
    } else {
      _selectedMultiverse = await Multiverse.fetch(idMultiverse);
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabController.dispose(); // Dispose TabController
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Country>(
      future: _country,
      builder: (context, AsyncSnapshot<Country> snapshot) {
        if (snapshot.hasError) {
          return ErrorWithBackButton(errorMessage: snapshot.error.toString());
        } else if (!snapshot.hasData) {
          return loadingCircularAndText('Loading country...');
        } else {
          Country country = snapshot.data!;
          // Set the clubs and players of the country
          country.clubsSelected = _selectedMultiverse == null
              ? country.clubsAll
              : country.clubsAll
                  .where((Club club) =>
                      club.idMultiverse == _selectedMultiverse!.id)
                  .toList();
          country.playersSelected = _selectedMultiverse == null
              ? country.playersAll
              : country.playersAll
                  .where((Player player) =>
                      player.idMultiverse == _selectedMultiverse!.id)
                  .toList();

          return Scaffold(
            appBar: AppBar(
              title: CountryFlagAndName(country: country),
              leading: goBackIconButton(context),
              actions: [
                IconButton(
                  tooltip: 'Change the country',
                  icon: Icon(iconCountries,
                      size: iconSizeLarge, color: Colors.green),
                  onPressed: () async {
                    _selectedCountry = await Navigator.push<Country>(
                      context,
                      CountriesSelectionPage.route(),
                    );
                    if (_selectedCountry != null) {
                      fetchCountry(_selectedCountry!.id);
                    }
                    setState(() {});
                  },
                ),
                IconButton(
                  tooltip: 'Change the multiverse',
                  icon: Icon(iconMultiverseSpeed,
                      size: iconSizeLarge,
                      color: _selectedMultiverse == null
                          ? Colors.orange
                          : Colors.green),
                  onPressed: () async {
                    if (_selectedMultiverse != null) {
                      setMultiverse(null);
                      context.showSnackBarSuccess(
                        'The multiverse has been reset',
                      );
                      return;
                    }
                    final multiverse = await Navigator.push<Multiverse>(
                      context,
                      MultiversePage.route(
                        _selectedMultiverse?.id,
                        isReturningMultiverse: true,
                      ),
                    );
                    setMultiverse(multiverse?.id);
                  },
                ),
              ],
            ),
            body: MaxWidthContainer(
                child: DefaultTabController(
              length: 3, // The number of outer tabs
              child: Column(
                children: [
                  TabBar(controller: _tabController, tabs: [
                    buildTabWithIcon(icon: iconCountries, text: country.name),
                    buildTabWithIcon(
                        icon: iconClub,
                        text: 'Clubs (${country.clubsSelected.length})'),
                    buildTabWithIcon(
                        icon: iconPlayers,
                        text: 'Players (${country.playersSelected.length})'),
                  ]),
                  Expanded(
                    child: TabBarView(controller: _tabController, children: [
                      /// Country presentation
                      _countryMainTab(
                          context, country, _selectedMultiverse?.id),

                      /// Clubs of the country
                      _clubsTab(context, country),

                      /// Players of the country
                      CountryPlayersTab(country: country),
                    ]),
                  ),
                ],
              ),
            )),
          );
        }
      },
    );
  }

  ListView _countryMainTab(
      BuildContext context, Country country, int? idMultiverse) {
    return ListView(
      children: [
        CountryTile(
            country: country, idMultiverse: idMultiverse, isClickable: false),
        ListTile(
          title: Text(
            'Clubs: ${country.clubsSelected.length} ${_selectedMultiverse == null ? '' : '(${country.clubsAll.length})'}',
            style: TextStyle(fontSize: fontSizeMedium),
          ),
          subtitle: Text(
            'Total number of clubs in this country',
            style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall),
          ),
          leading: Icon(iconClub, color: Colors.green, size: iconSizeMedium),
          shape: shapePersoRoundedBorder(),
          onTap: () {
            _tabController.animateTo(1); // Open the third tab
          },
        ),
        ListTile(
          title: Text(
            'Players: ${country.playersSelected.length} ${_selectedMultiverse == null ? '' : '(${country.playersAll.length})'}',
            style: TextStyle(fontSize: fontSizeMedium),
          ),
          subtitle: Text(
            'Total number of players in this country',
            style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall),
          ),
          leading: Icon(iconPlayers, color: Colors.green, size: iconSizeMedium),
          shape: shapePersoRoundedBorder(),
          onTap: () {
            _tabController.animateTo(2); // Open the third tab
          },
        ),
      ],
    );
  }

  Widget _clubsTab(BuildContext context, Country country) {
    if (country.clubsSelected.isEmpty) {
      return Center(
        child: Text('No club in this country',
            style: TextStyle(fontSize: fontSizeMedium)),
      );
    }
    return ListView.builder(
      itemCount: country.clubsSelected.length,
      itemBuilder: (context, index) {
        Club club = country.clubsSelected[index];

        return ListTile(
          title: DefaultTextStyle.merge(
            style: TextStyle(fontSize: fontSizeMedium),
            child: Row(
              children: [
                Expanded(child: getClubNameClickable(context, club)),
                formSpacer6,
                getLastResultsWidget(context, club),
              ],
            ),
          ),
          subtitle: DefaultTextStyle.merge(
            style: TextStyle(fontSize: fontSizeSmall),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                clubEloRow(context, club.id, club.clubData.eloPoints),
                formSpacer6,
                _selectedMultiverse == null
                    ? getMultiverseIconFromId_Clickable(
                        context, club.idMultiverse)
                    : Flexible(child: getClubRankingRow(context, club)),
              ],
            ),
          ),
          leading: Icon(iconClub, size: iconSizeMedium, color: Colors.green),
          shape: shapePersoRoundedBorder(),
        );
      },
    );
  }
}
