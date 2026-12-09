import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/config.dart';
import 'data/store.dart';
import 'services/account.dart';
import 'services/cloud.dart';
import 'services/desktop.dart';
import 'services/look.dart';
import 'services/media.dart';
import 'services/notifications.dart';
import 'services/push.dart';
import 'services/widget_bridge.dart';
import 'ui/anim.dart';
import 'ui/brand.dart';
import 'ui/style.dart';
import 'ui/art.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    final dir = await getApplicationSupportDirectory();
    Hive.init('${dir.path}/dearly');
  }
  var look = ('rose', ThemeMode.system);
  try {
    look = await Store.look();
  } catch (e) {
    debugPrint('Saved look unavailable: $e');
  }
  runApp(Splash(accent: accentOf(look.$1), mode: look.$2));
  final started = DateTime.now();

  final store = await Store.open();
  keepLook(store);
  final media = await Media.open();
  try {
    await Cloud.bootstrap();
  } catch (e) {
    debugPrint('Sync unavailable: $e');
  }
  await Desktop.init();

  final cloud = Cloud(store, media);
  final account = Account(store, cloud, media);
  final notifications = Notifications(store);
  final widgets = WidgetBridge(store, media: media);
  final nav = Nav();
  notifications.onOpen = nav.openKey;
  widgets.onOpen = nav.openTarget;
  Push.instance.onOpen = nav.openTarget;
  try {
    await cloud.init();
  } catch (e) {
    debugPrint('Sync start failed: $e');
  }

  final shown = DateTime.now().difference(started);
  const minimum = Duration(milliseconds: 1200);
  if (!Motion.reduce && shown < minimum) await Future<void>.delayed(minimum - shown);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: store),
        ChangeNotifierProvider.value(value: media),
        ChangeNotifierProvider.value(value: cloud),
        ChangeNotifierProvider.value(value: nav),
        Provider.value(value: account),
        Provider.value(value: notifications),
        Provider<WidgetBridge>(create: (_) => widgets, dispose: (_, w) => w.dispose()),
      ],
      child: const DearlyApp(),
    ),
  );

  unawaited(notifications.init());
  unawaited(widgets.init());
  unawaited(Push.instance.init(store, cloud));
}

class Splash extends StatelessWidget {
  const Splash({super.key, this.accent, this.mode = ThemeMode.system});

  final Accent? accent;
  final ThemeMode mode;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    themeMode: mode,
    theme: buildTheme(accent ?? accents.first, Brightness.light),
    darkTheme: buildTheme(accent ?? accents.first, Brightness.dark),
    home: const SplashView(),
  );
}

class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) => Backdrop(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FadeIn(child: Logo(size: 84, animated: true)),
            const SizedBox(height: 20),
            const FadeIn(index: 2, child: Wordmark(size: 34)),
            const SizedBox(height: 6),
            FadeIn(
              index: 3,
              child: Text(AppConfig.tagline, style: context.tt.bodyMedium?.copyWith(color: context.c.muted)),
            ),
            const SizedBox(height: 30),
            const FadeIn(index: 5, child: Loader()),
          ],
        ),
      ),
    ),
  );
}
