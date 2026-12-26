import 'package:flutter/material.dart';

import 'log.dart';
import 'reminders.dart';
import 'screens/home_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppState.instance.init();
  try {
    await Reminders.init();
  } catch (e) {
    log('reminders unavailable: $e');
  }
  runApp(MaterialApp(
    title: 'SpendSense',
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    home: const HomeScreen(),
  ));
}
