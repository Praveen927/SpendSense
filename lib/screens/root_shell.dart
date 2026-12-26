import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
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
  bool _navVisible = true;
  StreamSubscription<Uri?>? _widgetTaps;

  @override
  void initState() {
    super.initState();
    // A tap on the home-screen widget always lands on the entry box (tab 0).
    _widgetTaps =
        HomeWidget.widgetClicked.listen((_) => setState(() => _tab = 0));
  }

  @override
  void dispose() {
    _widgetTaps?.cancel();
    super.dispose();
  }

  // Scrolling down hides the bar; the first scroll up brings it back.
  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n.direction == ScrollDirection.reverse && _navVisible) {
      setState(() => _navVisible = false);
    } else if (n.direction == ScrollDirection.forward && !_navVisible) {
      setState(() => _navVisible = true);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final show = _navVisible && MediaQuery.of(context).viewInsets.bottom == 0;
    return Scaffold(
      body: Stack(children: [
        NotificationListener<UserScrollNotification>(
          onNotification: _onScroll,
          child: IndexedStack(
              index: _tab, children: const [HomeScreen(), DashboardScreen()]),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            ignoring: !show,
            child: AnimatedSlide(
              offset: show ? Offset.zero : const Offset(0, 1.6),
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              child: GlassNavBar(
                index: _tab,
                onChanged: (i) => setState(() {
                  _tab = i;
                  _navVisible = true;
                }),
                items: const [
                  (Icons.home_rounded, 'Home'),
                  (Icons.pie_chart_rounded, 'Dashboard')
                ],
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
