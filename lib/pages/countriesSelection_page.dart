import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/country.dart';
import 'package:opengoalz/models/country_service.dart';
import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/widgets/appDrawer.dart';
import 'package:opengoalz/widgets/country_tile.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';

class CountriesSelectionPage extends StatefulWidget {
  const CountriesSelectionPage({super.key});

  static Route<Country> route() {
    return MaterialPageRoute(
      builder: (context) => CountriesSelectionPage(),
    );
  }

  @override
  State<CountriesSelectionPage> createState() => _CountriesSelectionPageState();
}

class _CountriesSelectionPageState extends State<CountriesSelectionPage> {
  late final Future<List<Country>> _countries;
  bool _isSearching = false;
  String _searchQuery = '';
  String? _selectedContinent;

  @override
  void initState() {
    _countries = countryService.fetchCountries();

    super.initState();
  }

  void _startSearch() {
    setState(() {
      _isSearching = true;
    });
  }

  void _stopSearch() {
    setState(() {
      _isSearching = false;
      _searchQuery = '';
    });
  }

  void _updateSearchQuery(String newQuery) {
    setState(() {
      _searchQuery = newQuery;
    });
  }

  List<Country> _filterCountries(List<Country> countries) {
    final query = _searchQuery.trim().toLowerCase();
    return countries
        .where((country) =>
            country.name.toLowerCase().contains(query) ||
            (country.localName?.toLowerCase().contains(query) ?? false))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _countries,
      builder: (context, AsyncSnapshot<List<Country>> snapshot) {
        if (snapshot.hasError) {
          return ErrorWithBackButton(errorMessage: snapshot.error.toString());
        } else if (!snapshot.hasData) {
          return loadingCircularAndText('Loading countries...');
        } else {
          List<Country> countries = snapshot.data!;
          final filteredCountries = _filterCountries(countries);

          // Group and sort countries by continent, ensuring 'Others' is last
          Map<String, List<Country>> countriesByContinent = (() {
            Map<String, List<Country>> countriesByContinent = {};
            for (Country country in filteredCountries) {
              for (String? continent in country.continents) {
                if (continent == null ||
                    continent.isEmpty ||
                    continent == 'Antarctica') {
                  continent = 'Others';
                }

                if (!countriesByContinent.containsKey(continent)) {
                  countriesByContinent[continent] = [];
                }
                countriesByContinent[continent]!.add(country);
              }
            }

            List<String> sortedContinents = countriesByContinent.keys.toList()
              ..sort((a, b) {
                if (a == 'Others') return 1;
                if (b == 'Others') return -1;
                return a.compareTo(b);
              });

            return {
              for (var continent in sortedContinents)
                continent: countriesByContinent[continent]!
            };
          })();

          // The continent chosen may have no country found by the search
          final String? continentShown =
              countriesByContinent.containsKey(_selectedContinent)
                  ? _selectedContinent
                  : countriesByContinent.keys.firstOrNull;
          final List<Country> countriesShown =
              countriesByContinent[continentShown] ?? [];

          return Scaffold(
            appBar: AppBar(
              title: _isSearching
                  ? TextField(
                      onChanged: _updateSearchQuery,
                      autofocus: true,
                      style: TextStyle(fontSize: fontSizeMedium),
                      decoration: InputDecoration(
                        hintText: 'Search countries...',
                        border: InputBorder.none,
                      ),
                    )
                  : const Text('Countries'),
              actions: [
                _isSearching
                    ? IconButton(
                        tooltip: 'Clear Search',
                        icon: Icon(Icons.clear,
                            size: iconSizeMedium, color: Colors.red),
                        onPressed: _stopSearch,
                      )
                    : IconButton(
                        tooltip: 'Search Countries',
                        icon: Icon(Icons.search,
                            size: iconSizeMedium, color: Colors.green),
                        onPressed: _startSearch,
                      ),
              ],
            ),
            drawer: const AppDrawer(),
            body: MaxWidthContainer(
              child: continentShown == null
                  ? Center(
                      child: Text('No country found',
                          style: TextStyle(fontSize: fontSizeMedium)))
                  : Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(6.0),
                          child: DropdownButton<String>(
                            value: continentShown,
                            onChanged: (String? newValue) {
                              setState(() {
                                _selectedContinent = newValue;
                              });
                            },
                            items: countriesByContinent.keys
                                .map<DropdownMenuItem<String>>(
                                    (String continent) {
                              return DropdownMenuItem<String>(
                                value: continent,
                                child: Row(
                                  children: [
                                    Icon(Icons.flag,
                                        size: iconSizeMedium,
                                        color: continent == 'Others'
                                            ? Colors.red
                                            : Colors.green),
                                    SizedBox(width: 8),
                                    Text(
                                        '$continent (${countriesByContinent[continent]!.length})',
                                        style: TextStyle(
                                            fontSize: fontSizeMedium)),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        Expanded(
                          child: ListView.builder(
                            itemCount: countriesShown.length,
                            itemBuilder: (context, index) {
                              final Country country = countriesShown[index];
                              return ListTile(
                                leading: CountryFlagWidget(
                                    countryCode: country.iso2),
                                title: Text(country.name,
                                    style: TextStyle(
                                        fontSize: fontSizeMedium,
                                        fontWeight: FontWeight.bold)),
                                subtitle: country.localName == null
                                    ? null
                                    : Text(
                                        country.localName!,
                                        style: styleItalicBlueGrey.copyWith(
                                            fontSize: fontSizeSmall),
                                      ),
                                onTap: () {
                                  if (continentShown == 'Others') {
                                    context.showSnackBarError(
                                        'Cannot select country from continent "Others"');
                                    return;
                                  }
                                  country.selectedContinent = continentShown;
                                  Navigator.pop(context, country);
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    ),
            ),
          );
        }
      },
    );
  }
}
