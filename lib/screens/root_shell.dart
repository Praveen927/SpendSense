import 'dart:async';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import '../widgets/glass.dart';
import 'dashboard_screen.dart';
import 'home_screen.dart';

/// Home and Dashboard tabs with a floating glass bar.
class RootShell extends StatefulWidget {
  const RootShell({super.key});
  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _tab = 0;
  StreamSubscription<Uri?>? _widgetTaps;

  @override
  void initState() {
    super.initState();
    // A tap on the home-screen widget always lands on the entry box (tab 0).
    _widgetTaps = HomeWidget.widgetClicked.listen((_) => setState(() => _tab = 0));
  }

  @override
  void dispose() {
    _widgetTaps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        extendBody: true,
        body: IndexedStack(index: _tab, children: const [HomeScreen(), DashboardScreen()]),
        bottomNavigationBar: GlassNavBar(
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
          items: const [(Icons.home_rounded, 'Home'), (Icons.pie_chart_rounded, 'Dashboard')],
        ),
      );
}
