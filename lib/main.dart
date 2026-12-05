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
import 'services/media.dart';
import 'services/notifications.dart';
import 'services/widget_bridge.dart';
import 'ui/glass.dart';
import 'ui/logo.dart';
import 'ui/motion.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Splash());
  final started = DateTime.now();

  if (!kIsWeb) {
    final dir = await getApplicationSupportDirectory();
    Hive.init('${dir.path}/dearly');
  }
  final store = await Store.open();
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
  final widgets = WidgetBridge(store);
  final nav = Nav();
  notifications.onOpen = nav.openKey;
  widgets.onOpen = nav.openTarget;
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
}

class Splash extends StatelessWidget {
  const Splash({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(accents.first, Brightness.light),
    darkTheme: buildTheme(accents.first, Brightness.dark),
    home: const SplashView(),
  );
}

class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AppBackground(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Entrance(scale: true, child: Logo(size: 108, animated: true)),
            const SizedBox(height: 22),
            const Entrance(index: 3, child: Wordmark(size: 46)),
            const SizedBox(height: 6),
            Entrance(
              index: 5,
              child: Text(AppConfig.tagline, style: context.tt.bodyMedium?.copyWith(color: context.d.muted)),
            ),
            const SizedBox(height: 34),
            const Entrance(index: 7, child: Dots(color: Color(0xFFE8365D), size: 8)),
          ],
        ),
      ),
    ),
  );
}
