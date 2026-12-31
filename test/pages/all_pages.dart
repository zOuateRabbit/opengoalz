import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/app_theme.dart';
import 'package:opengoalz/models/club/page/club_page.dart';
import 'package:opengoalz/models/league/page/league_page.dart';
import 'package:opengoalz/models/player/embodied/player_embodied_offers_page.dart';
import 'package:opengoalz/models/player/pages/players_page.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/pages/calendar_page.dart';
import 'package:opengoalz/pages/chat_page.dart';
import 'package:opengoalz/pages/continent_page.dart';
import 'package:opengoalz/pages/countriesSelection_page.dart';
import 'package:opengoalz/pages/country/country_page.dart';
import 'package:opengoalz/pages/finances_page.dart';
import 'package:opengoalz/pages/game_page.dart';
import 'package:opengoalz/pages/games_page.dart';
import 'package:opengoalz/pages/login_page.dart';
import 'package:opengoalz/pages/mails_page.dart';
import 'package:opengoalz/pages/multiverse_page.dart';
import 'package:opengoalz/pages/register_page.dart';
import 'package:opengoalz/pages/reset_password_page.dart';
import 'package:opengoalz/pages/scouts_page/scouts_page.dart';
import 'package:opengoalz/pages/settings_page.dart';
import 'package:opengoalz/pages/staff_page.dart';
import 'package:opengoalz/pages/teamCompPage.dart';
import 'package:opengoalz/pages/teamCompsPage.dart';
import 'package:opengoalz/pages/transfer_page.dart';
import 'package:opengoalz/pages/user_page/user_page.dart';
import 'package:opengoalz/provider_theme_app.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/provider_version.dart';
import 'package:opengoalz/widgets/appDrawer.dart';
import 'package:opengoalz/widgets/clubHistoryPage.dart';
import 'package:provider/provider.dart';

import '../sample_server.dart';

final _pictures = Platform.environment['PICTURES'];

final allPages = <String, Widget Function(UserSessionProvider)>{
  'login': (_) => const LoginPage(),
  'register': (_) => const RegisterPage(isRegistering: true),
  'reset_password': (_) => const ResetPasswordPage(),
  'home': (_) => const UserPage(),
  'menu': (_) => const Scaffold(body: AppDrawer()),
  'settings': (_) => SettingsPage(),
  'club': (_) => const ClubPage(idClub: 1),
  'club_history': (user) => ClubHistoryPage(club: user.user.selectedClub!),
  'finances': (user) => FinancesPage(club: user.user.selectedClub!),
  'calendar': (_) => const CalendarPage(idClub: 1),
  'staff': (_) => const StaffPage(idClub: 1),
  'scouts': (_) => const ScoutsPage(),
  'transfers': (_) => const TransferPage(idClub: 1),
  'mails': (_) => MailsPage(),
  'chat': (_) => const ChatPage(),
  'players': (_) =>
      PlayersPage(playerSearchCriterias: PlayerSearchCriterias(idClub: [1])),
  'player': (_) =>
      PlayersPage(playerSearchCriterias: PlayerSearchCriterias(idPlayer: [1])),
  'offers': (_) => const PlayerEmbodiedOffersPage(playerId: 4),
  'games': (_) => const GamesPage(idClub: 1),
  'game': (_) => const GamePage(idGame: 1, idSelectedClub: 1),
  'league': (_) => const LeaguePage(idLeague: 3, idSelectedClub: 1),
  'line_ups': (_) => const TeamCompsPage(idClub: 1, seasonNumber: 2),
  'line_up': (_) => TeamCompPage.withId(idTeamcomp: 3),
  'worlds': (_) => const MultiversePage(idMultiverse: 1),
  'countries': (_) => const CountriesSelectionPage(),
  'country': (_) => const CountryPage(idCountry: 1),
  'continent': (_) => const ContinentPage(nameContinent: 'Europe'),
};

/// Opens each page, then each of its tabs, on a screen of this size: everything
/// has to fit.
///
/// To also get their pictures: PICTURES=<folder> flutter test test/pages
void testAllPages(String device, Size size, {required bool isDark}) {
  setUpAll(prepare);

  for (final name in allPages.keys) {
    testWidgets('$name on a $device', (tester) async {
      final boundary = await openPage(tester, name, size, isDark);
      await takePicture(tester, boundary, '${name}_$device');

      // The other tabs, from the last one to open the ones inside the first
      // tab, then those that the other tabs have shown
      final tabs = find.byType(Tab, skipOffstage: false);
      final seen = <String>{};
      for (final isBackwards in [true, false]) {
        for (var i = 0; i < tabs.evaluate().length; i++) {
          final index = isBackwards ? tabs.evaluate().length - 1 - i : i;
          final tab = tabs.at(index);
          final label = tester
              .widgetList<Text>(find.descendant(
                  of: tab,
                  matching: find.byType(Text, skipOffstage: false),
                  skipOffstage: false))
              .map((text) => text.data)
              .join();
          if (!seen.add(label)) continue;
          await tester.ensureVisible(tab);
          await tester.tap(tab, warnIfMissed: false);
          await load(tester);
          await takePicture(tester, boundary,
              '${name}_${device}_tab_${label.replaceAll(RegExp(r'\W+'), '')}');
        }
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });
  }
}

/// Starts the sample server and loads the fonts, before the tests
Future<void> prepare() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await startSampleServer();
  await loadAppFonts(Platform.environment['FLUTTER_ROOT']!,
      (path) async => (await File(path).readAsBytes()).buffer.asByteData());
}

/// Opens a page of [allPages], and returns the key to take its picture
Future<GlobalKey> openPage(
    WidgetTester tester, String name, Size size, bool isDark) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late UserSessionProvider user;
  await tester.pumpWidget(const SizedBox());
  await tester.runAsync(() async =>
      user = await sampleUser(tester.element(find.byType(SizedBox))));
  addTearDown(user.stop);

  final boundary = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(
    key: boundary,
    child: MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: user),
        ChangeNotifierProvider(create: (_) => VersionProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: ScreenUtilInit(
        designSize: const Size(393, 852),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: getTheme(isDark),
          home: allPages[name]!(user),
        ),
      ),
    ),
  ));
  await load(tester);
  return boundary;
}

/// Waits for the requests, then for the ones of the widgets they show
Future<void> load(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> takePicture(
    WidgetTester tester, GlobalKey boundary, String name) async {
  if (_pictures == null) return;
  await tester.runAsync(() async {
    final image = await (boundary.currentContext!.findRenderObject()!
            as RenderRepaintBoundary)
        .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_pictures/$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
  });
}
