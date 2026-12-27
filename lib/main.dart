import 'dart:async';

import 'package:flutter/material.dart';

import 'log.dart';
import 'reminders.dart';
import 'screens/onboarding_screen.dart';
import 'screens/root_shell.dart';
import 'screens/splash_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';
import 'widgets/glass.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MoneyManagerApp());
}

class MoneyManagerApp extends StatelessWidget {
  const MoneyManagerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Money Manager',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        builder: (_, child) => AppBackground(child: child!),
        home: const _Boot(),
      );
}

enum _Phase { splash, onboarding, home }

/// Splash while the database and dictionaries load (at least a moment, so it
/// does not flash), then first-run onboarding if needed, then the app.
class _Boot extends StatefulWidget {
  const _Boot();
  @override
  State<_Boot> createState() => _BootState();
}

class _BootState extends State<_Boot> {
  _Phase _phase = _Phase.splash;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      await Future.wait([
        AppState.instance.init(),
        Future<void>.delayed(const Duration(milliseconds: 1400)),
      ]);
    } catch (e) {
      log('start-up failed: $e'); // carry on: Home shows what it can
    }
    if (!mounted) return;
    if (AppState.instance.onboarded) {
      unawaited(_enterApp());
    } else {
      setState(() => _phase = _Phase.onboarding);
    }
  }

  Future<void> _enterApp() async {
    setState(() => _phase = _Phase.home);
    try {
      await Reminders.init(); // asks for notification permission on Android 13+
    } catch (e) {
      log('reminders unavailable: $e');
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        child: switch (_phase) {
          _Phase.splash => const SplashScreen(key: ValueKey('splash')),
          _Phase.onboarding => OnboardingScreen(
              key: const ValueKey('onboarding'),
              onDone: (name, download) async {
                await AppState.instance
                    .completeOnboarding(name, download: download);
                unawaited(_enterApp());
              }),
          _Phase.home => const RootShell(key: ValueKey('home')),
        },
      );
}
