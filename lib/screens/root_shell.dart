import 'dart:async';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import '../widgets/glass.dart';
import 'add_entry.dart';
import 'dashboard_screen.dart';
import 'home_screen.dart';
import 'more_screen.dart';
import 'transactions_screen.dart';
import 'package:solar_icons/solar_icons.dart';

/// Home, Transactions, Dashboard and More tabs with a floating glass bar.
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
    // A tap on the home-screen widget goes straight to typing a new entry.
    _widgetTaps = HomeWidget.widgetClicked.listen((_) => _typeEntry());
    HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) {
      if (uri != null) _typeEntry();
    });
  }

  // After the frame, so the shell is on screen before the sheet opens.
  void _typeEntry() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(showTypeEntry(context));
      });

  void _go(int i) => setState(() {
        _tab = i;
        _navVisible = true;
      });

  @override
  void dispose() {
    _widgetTaps?.cancel();
    super.dispose();
  }

  // Hide only when a list has really scrolled down (it can scroll and is past the
  // top); any scroll up, or being back at the top, shows the bar again.
  bool _onScroll(ScrollUpdateNotification n) {
    final m = n.metrics;
    if (m.axis != Axis.vertical || n.depth != 0) return false;
    final delta = n.scrollDelta ?? 0;
    if (delta > 2 && m.pixels > 40 && m.maxScrollExtent > 0 && _navVisible) {
      setState(() => _navVisible = false);
    } else if ((delta < -2 || m.pixels <= 0) && !_navVisible) {
      setState(() => _navVisible = true);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final show = _navVisible && MediaQuery.of(context).viewInsets.bottom == 0;
    return Scaffold(
      body: Stack(children: [
        NotificationListener<ScrollUpdateNotification>(
          onNotification: _onScroll,
          child: IndexedStack(index: _tab, children: [
            HomeScreen(onViewAll: () => _go(1)),
            const TransactionsScreen(),
            const DashboardScreen(),
            const MoreScreen(),
          ]),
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
                onChanged: _go,
                onAdd: () => unawaited(showAddMenu(context)),
                items: const [
                  (SolarIconsBold.home2, SolarIconsOutline.home2, 'Home'),
                  (
                    SolarIconsBold.billList,
                    SolarIconsOutline.billList,
                    'Transactions'
                  ),
                  (
                    SolarIconsBold.pieChart2,
                    SolarIconsOutline.pieChart2,
                    'Dashboard'
                  ),
                  (SolarIconsBold.tuning, SolarIconsOutline.tuning, 'More'),
                ],
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
