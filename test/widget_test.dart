import 'dart:io';

import 'package:dearly/app.dart';
import 'package:dearly/core/dates.dart';
import 'package:dearly/core/models.dart';
import 'package:dearly/core/usage.dart';
import 'package:dearly/data/music.dart';
import 'package:dearly/data/store.dart';
import 'package:dearly/screens/games/four.dart';
import 'package:dearly/screens/games/tictac.dart';
import 'package:dearly/screens/onboarding.dart';
import 'package:dearly/screens/watch.dart';
import 'package:dearly/services/account.dart';
import 'package:dearly/services/cloud.dart';
import 'package:dearly/services/links.dart';
import 'package:dearly/services/media.dart';
import 'package:dearly/services/notifications.dart';
import 'package:dearly/services/widget_bridge.dart';
import 'package:dearly/ui/anim.dart';
import 'package:dearly/ui/kit.dart';
import 'package:dearly/ui/style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

late Store store;
late Media media;
late Cloud cloud;
late Account account;

Widget harness(Nav nav, {Widget home = const DearlyApp()}) => MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: store),
    ChangeNotifierProvider.value(value: media),
    ChangeNotifierProvider.value(value: cloud),
    ChangeNotifierProvider.value(value: nav),
    Provider.value(value: account),
    Provider.value(value: Notifications(store)),
    Provider.value(value: WidgetBridge(store)),
  ],
  child: home,
);

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void size(WidgetTester tester, double width, double height) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() async {
    Motion.reduce = true;
    Fonts.google = false;
    Haptic.enabled = false;
    final dir = await Directory.systemTemp.createTemp('dearly_test');
    Hive.init(dir.path);
    store = await Store.open();
    media = await Media.open();
    cloud = Cloud(store, media);
    account = Account(store, cloud, media);
    store.onboarded = true;
    await account.startDemo();
  });

  test('demo space is seeded with a couple', () {
    expect(store.signedIn, isTrue);
    expect(store.isDemo, isTrue);
    expect(store.myName, 'Adam');
    expect(store.partnerName, 'Maya');
    expect(store.daysTogether, 1204);
    expect(store.facts(aboutPartner: true), isNotEmpty);
    expect(store.upcomingDays(), isNotEmpty);
    expect(store.moments(), isNotEmpty);
    expect(store.alerts(), isNotEmpty);
  });

  test('yearly dates roll forward and repeats advance', () {
    final from = DateTime(2026, 3, 10);
    expect(nextYearly(DateTime(2020, 3, 10), from), DateTime(2026, 3, 10));
    expect(nextYearly(DateTime(2020, 3, 9), from), DateTime(2027, 3, 9));
    expect(nextYearly(DateTime(2020, 2, 29), DateTime(2027, 1, 1)).month, 2);
    final next = nextRepeat(DateTime(2026, 1, 1, 9), 'weekly', DateTime(2026, 1, 20, 10));
    expect(next.isAfter(DateTime(2026, 1, 20, 10)), isTrue);
    expect(next.weekday, DateTime(2026, 1, 1).weekday);
  });

  test('items marked only me stay private and edits mark them for sync', () {
    final item = store.add(Kind.fact, {'category': 'gifts', 'text': 'Film camera'}, onlyMe: true);
    expect(item.isPrivate, isTrue);
    expect(item.dirty, isTrue);
    store.markClean({item.id: item.updatedAt});
    expect(store.find(item.id)!.dirty, isFalse);
    store.update(item, {'text': 'Film camera, the green one'});
    expect(store.find(item.id)!.dirty, isTrue);
    store.remove(item);
    expect(store.find(item.id), isNull);
  });

  test('passcode locks and unlocks', () {
    store.setPasscode('2580');
    expect(store.hasPasscode, isTrue);
    expect(store.checkPasscode('0000'), isFalse);
    expect(store.checkPasscode('2580'), isTrue);
    store.setPasscode(null);
    expect(store.hasPasscode, isFalse);
  });

  test('games start with alternating first player', () {
    TicTacScreen.start(store);
    final first = store.activeGame('tictac')!;
    expect(first.ints('board'), List.filled(9, 0));
    expect(first.s('status'), 'playing');
    FourScreen.start(store);
    expect(store.activeGame('four')!.ints('board').length, FourScreen.cols * FourScreen.rows);
    expect(store.waitingGames(), 0);
  });

  test('links and song names from any app are read as songs', () {
    expect(parseLink('https://soundcloud.com/artist/sets/summer').service, MusicService.soundcloud);
    expect(parseLink('https://soundcloud.com/artist/sets/summer').kind, 'playlist');
    expect(parseLink('https://www.deezer.com/en/track/3135556').kind, 'song');
    expect(parseLink('https://tidal.com/browse/playlist/abc-123').service, MusicService.tidal);
    expect(parseLink('https://music.amazon.com/albums/B01?trackAsin=B02').kind, 'song');
    final lines = parseSongList(
      [
        'https://open.spotify.com/track/0tgVpDi06FyKpA1z0VMD4v https://open.spotify.com/track/1dGr1c8CrMLDpV6mPbImSI',
        '1. Perfect by Ed Sheeran',
        '22 - Taylor Swift',
        'https://open.spotify.com/track/0tgVpDi06FyKpA1z0VMD4v',
        '',
      ].join('\n'),
      searchIn: MusicService.apple,
    );
    expect(lines.length, 4);
    expect(lines[0].link.service, MusicService.spotify);
    expect(lines[2].title, 'Perfect');
    expect(lines[2].artist, 'Ed Sheeran');
    expect(lines[2].link.search, isTrue);
    expect(lines[2].link.url, startsWith('https://music.apple.com/search?term='));
    expect(lines[3].title, '22');
  });

  test('pasted songs land in a playlist without duplicates', () {
    final mix = store.addPlaylist('Test mix');
    final before = store.tracks.length;
    final lines = parseSongList('https://www.youtube.com/watch?v=lp-EO5I60KA\nSunflower by Post Malone');
    final added = store.importSongs(lines, mix.id);
    expect(added.length, 1);
    expect(store.tracks.length, before + 1);
    expect(store.tracksIn(mix.id).length, 2);
    expect(store.playlists.map((p) => p.id), contains(mix.id));
    store.removeFromList(store.tracksIn(mix.id).first, mix.id);
    expect(store.tracksIn(mix.id).length, 1);
    for (final t in added) {
      store.remove(t);
    }
    store.remove(mix);
  });

  test('shows from streaming apps start together with a shared remote', () {
    expect(parseLink('https://www.netflix.com/title/80057281').service, MusicService.netflix);
    expect(parseLink('https://www.netflix.com/title/80057281').kind, 'show');
    expect(parseLink('https://www.primevideo.com/detail/0ABCDEFGH/').service, MusicService.prime);
    expect(parseLink('https://www.disneyplus.com/series/bluey/abc').service, MusicService.disney);
    expect(parseLink('https://tv.apple.com/us/show/ted-lasso/umc.cmc.vtoh0mn0xn7t3c643xqonfzy').title, 'Ted Lasso');
    expect(readTime('42:10'), 2530);
    expect(readTime('1:05:30'), 3930);
    expect(readTime('soon'), isNull);
    expect(showTime(3930), '1:05:30');
    final show = store.addTrack(parseLink('https://www.netflix.com/title/80057281'), title: 'Test show', watch: true);
    expect(store.shows, contains(show));
    expect(store.tracks, isNot(contains(show)));
    final l = store.requestListen(show);
    store.acceptListen(l, as: store.partnerId);
    var fresh = store.find(l.id)!;
    expect(fresh.s('status'), MusicKeys.paused);
    expect(fresh.data['ready'], isTrue);
    expect(store.isReady(fresh, store.partnerId), isTrue);
    expect(store.isReady(fresh, store.me), isFalse);
    store.markReady(fresh, true);
    fresh = store.find(l.id)!;
    expect(store.isReady(fresh, store.me), isTrue);
    store.resumeListen(0, fresh, const Duration(seconds: 5));
    fresh = store.find(l.id)!;
    expect(fresh.s('status'), MusicKeys.playing);
    expect(fresh.data.containsKey('ready'), isFalse);
    store.pauseListen(125, fresh);
    fresh = store.find(l.id)!;
    expect(fresh.n('position'), 125);
    expect(fresh.strings('readyBy'), isEmpty);
    expect(fresh.s('actor'), store.me);
    store.endListen(fresh);
    store.remove(show);
  });

  testWidgets('phone layout shows every tab', (tester) async {
    size(tester, 400, 860);
    final nav = Nav();
    await tester.pumpWidget(harness(nav));
    await settle(tester);
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Maya'), findsWidgets);
    expect(find.byTooltip('Love notes'), findsOneWidget);

    for (final entry in {Nav.partner: 'Favourite dishes', Nav.moments: 'Timeline', Nav.play: 'Tic-tac-hearts', Nav.days: 'Special days'}.entries) {
      nav.go(entry.key);
      await settle(tester);
      expect(find.text(entry.value), findsWidgets, reason: 'tab ${entry.key}');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('wide layout uses the side rail and opens settings', (tester) async {
    size(tester, 1320, 900);
    final nav = Nav();
    await tester.pumpWidget(harness(nav));
    await settle(tester);
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await settle(tester);
    expect(find.text('Together since'), findsOneWidget);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('APPEARANCE'), 200, scrollable: list);
    expect(find.text('APPEARANCE'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Leave the demo'), 200, scrollable: list);
    expect(find.text('Leave the demo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a game of tic-tac-hearts can be won', (tester) async {
    size(tester, 400, 860);
    final nav = Nav()..tab = Nav.play;
    await tester.pumpWidget(harness(nav));
    await settle(tester);
    await tester.tap(find.text('Tic-tac-hearts'));
    await settle(tester);
    TicTacScreen.start(store);
    await settle(tester);
    for (var i = 0; i < 9; i++) {
      expect(find.byKey(ValueKey('tictac-cell-$i')), findsOneWidget);
    }
    for (final i in [0, 3, 1, 4, 2]) {
      await tester.tap(find.byKey(ValueKey('tictac-cell-$i')));
      await settle(tester);
    }
    final game = store.activeGame('tictac')!;
    expect(game.s('status'), 'done');
    expect(game.ints('line'), [0, 1, 2]);
    expect(find.text('Play again'), findsOneWidget);
  });

  testWidgets('features switched off by an admin leave the app', (tester) async {
    size(tester, 400, 860);
    cloud.features = {'games': false, 'map': false, 'vault': false};
    addTearDown(() => cloud.features = const {});
    final nav = Nav()..tab = Nav.play;
    await tester.pumpWidget(harness(nav));
    await settle(tester);
    expect(find.text('Games'), findsNothing);
    expect(find.text('Tic-tac-hearts'), findsNothing);
    nav.go(Nav.moments);
    await settle(tester);
    expect(find.text('Timeline'), findsOneWidget);
    expect(find.text('Places'), findsNothing);
    expect(find.text('Locked'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('just me keeps the private notebook and hides shared parts', (tester) async {
    size(tester, 400, 860);
    store.usage = Usage.solo;
    addTearDown(() => store.usage = Usage.together);
    final nav = Nav();
    await tester.pumpWidget(harness(nav));
    await settle(tester);
    expect(store.solo, isTrue);
    expect(find.text('Send some love'), findsNothing);
    expect(find.text('How are you feeling?'), findsNothing);
    expect(find.text("Today's question"), findsNothing);
    await tester.scrollUntilVisible(find.text('Do you know?'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Do you know?'), findsOneWidget);
    expect(find.byTooltip('Love notes'), findsNothing);

    nav.go(Nav.play);
    await settle(tester);
    expect(find.text('Know me quiz'), findsOneWidget);
    expect(find.text('Questions to ask'), findsOneWidget);
    expect(find.text('Date idea picker'), findsOneWidget);
    expect(find.text('Tic-tac-hearts'), findsNothing);
    expect(find.text('Draw and send'), findsNothing);

    nav.go(Nav.partner);
    await settle(tester);
    expect(find.text('Favourite dishes'), findsWidgets);
    expect(find.text('Me'), findsNothing);

    store.usage = Usage.together;
    nav.go(Nav.home);
    await settle(tester);
    await tester.scrollUntilVisible(find.text('Send some love'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Send some love'), findsOneWidget);
    expect(find.text('Do you know?'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the first run asks how Ourly will be used', (tester) async {
    size(tester, 400, 860);
    store.usage = Usage.together;
    await tester.pumpWidget(
      harness(
        Nav(),
        home: MaterialApp(theme: buildTheme(accentOf(store.accent), Brightness.light), home: const Onboarding()),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Skip'));
    await settle(tester);
    expect(find.text('She or he?'), findsOneWidget);
    expect(find.text('Choose one to continue'), findsOneWidget);
    await tester.tap(find.text('She'));
    await settle(tester);
    expect(store.accent, 'rose');
    expect(store.themeMode, ThemeMode.light);
    await tester.tap(find.text('He'));
    await settle(tester);
    expect(store.accent, 'violet');
    expect(store.themeMode, ThemeMode.dark);
    await tester.tap(find.text('Continue'));
    await settle(tester);
    expect(find.text('How will you use Ourly?'), findsOneWidget);
    expect(find.text('Choose one to continue'), findsOneWidget);
    expect(find.text('Private to you. They never get an invite.'), findsOneWidget);
    expect(find.text('Games for two and doodles'), findsOneWidget);
    await tester.tap(find.text('Just me'));
    await settle(tester);
    await tester.tap(find.text('Continue'));
    await settle(tester);
    expect(store.onboarded, isTrue);
    expect(store.solo, isTrue);
    expect(store.profile.s('usage'), Usage.solo);
    expect(tester.takeException(), isNull);
    store.usage = Usage.together;
    store.accent = 'rose';
    store.themeMode = ThemeMode.system;
    expect(store.solo, isFalse);
  });

  testWidgets('maintenance mode shows the paused screen', (tester) async {
    size(tester, 400, 860);
    cloud.maintenance = 'Back in ten minutes.';
    addTearDown(() => cloud.maintenance = '');
    await tester.pumpWidget(harness(Nav()));
    await settle(tester);
    expect(find.text('Back soon'), findsOneWidget);
    expect(find.text('Back in ten minutes.'), findsOneWidget);
    expect(find.text('Check again'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
