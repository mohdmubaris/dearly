import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/config.dart';
import 'data/store.dart';
import 'screens/auth.dart';
import 'screens/lock.dart';
import 'screens/mini.dart';
import 'screens/notes.dart';
import 'screens/onboarding.dart';
import 'screens/paused.dart';
import 'screens/setup.dart';
import 'screens/shell.dart';
import 'services/cloud.dart';
import 'services/desktop.dart';
import 'services/notifications.dart';
import 'services/widget_bridge.dart';
import 'ui/glass.dart';
import 'ui/motion.dart';
import 'ui/theme.dart';

final rootNav = GlobalKey<NavigatorState>();

class Nav extends ChangeNotifier {
  int tab = 0;
  final Map<int, int> sub = {};
  String? focus;

  static const home = 0;
  static const partner = 1;
  static const moments = 2;
  static const play = 3;
  static const days = 4;

  void go(int target, {int? section, String? focus}) {
    rootNav.currentState?.popUntil((r) => r.isFirst);
    tab = target;
    if (section != null) sub[target] = section;
    this.focus = focus;
    notifyListeners();
  }

  void setSection(int target, int section) {
    sub[target] = section;
    notifyListeners();
  }

  void openKey(String key) {
    if (key.startsWith('r:')) {
      go(days, section: 1);
    } else if (key.startsWith('n:')) {
      openTarget('notes');
    } else {
      go(days, section: 0);
    }
  }

  void openTarget(String target) {
    switch (target) {
      case 'days':
        go(days, section: 0);
      case 'notes':
        go(home);
        rootNav.currentState?.push(MaterialPageRoute(builder: (_) => const NotesScreen()));
      default:
        go(home);
    }
  }
}

class DearlyApp extends StatelessWidget {
  const DearlyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final accent = accentOf(store.accent);
    Haptic.enabled = store.hapticsOn;
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      navigatorKey: rootNav,
      themeMode: store.themeMode,
      theme: buildTheme(accent, Brightness.light),
      darkTheme: buildTheme(accent, Brightness.dark),
      themeAnimationDuration: Motion.medium,
      builder: (context, child) => Stack(
        children: [
          ?child,
          if (store.signedIn && store.locked) const Positioned.fill(child: LockScreen()),
        ],
      ),
      home: const Gate(),
    );
  }
}

class Gate extends StatefulWidget {
  const Gate({super.key});

  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final store = context.read<Store>();
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      store.lock();
    } else if (state == AppLifecycleState.resumed) {
      context.read<Cloud>().onResume();
      context.read<Notifications>().reschedule();
      context.read<WidgetBridge>().push();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final paused = context.select<Cloud, bool>((c) => c.paused);
    final Widget child;
    if (!store.signedIn) {
      child = store.onboarded ? const AuthScreen(key: ValueKey('auth')) : const Onboarding(key: ValueKey('intro'));
    } else if (paused) {
      child = const PausedScreen(key: ValueKey('paused'));
    } else if (!store.setupDone) {
      child = const SetupScreen(key: ValueKey('setup'));
    } else {
      child = ValueListenableBuilder<bool>(
        key: const ValueKey('app'),
        valueListenable: Desktop.mini,
        builder: (context, mini, _) => mini ? const MiniCard() : const Shell(),
      );
    }
    return AnimatedSwitcher(duration: Motion.slow, switchInCurve: Motion.curve, child: child);
  }
}
