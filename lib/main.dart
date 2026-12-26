import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppState.instance.init();
  runApp(MaterialApp(
    title: 'SpendSense',
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    home: const HomeScreen(),
  ));
}
