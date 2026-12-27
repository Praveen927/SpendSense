import 'dart:async';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/motion.dart';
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

class _RootShellState extends State<RootShell>
    with SingleTickerProviderStateMixin {
  int _tab = 0;
  bool _navVisible = true;
  bool _dialOpen = false; // the + speed-dial
  // Plays on every tab change: the new tab fades in and rises a few pixels.
  late final _fade = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 260), value: 1);
  late final _eased =
      CurvedAnimation(parent: _fade, curve: Curves.easeOutCubic);
  StreamSubscription<Uri?>? _widgetTaps;

  @override
  void initState() {
    super.initState();
    // A tap on the home-screen widget goes straight to typing a new entry.
    _widgetTaps = HomeWidget.widgetClicked.listen((_) => _typeEntry());
    HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) {
      // Cold start: wait out the splash -> Home cross-fade (450 ms) first.
      if (uri != null) {
        unawaited(Future<void>.delayed(
            const Duration(milliseconds: 600), _typeEntry));
      }
    });
  }

  // After the frame, so the shell is on screen before the sheet opens.
  void _typeEntry() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _add(showTypeEntry);
      });
  bool _sheetOpen = false;

  void _go(int i) {
    if (i != _tab) unawaited(_fade.forward(from: 0));
    currentTab.value = i;
    setState(() {
      _tab = i;
      _navVisible = true;
      _dialOpen = false;
    });
  }

  // Closes the speed-dial, then opens the chosen way of adding.
  void _add(Future<void> Function(BuildContext) open) {
    setState(() => _dialOpen = false);
    if (_sheetOpen) return; // e.g. a widget tap while a sheet is already up
    _sheetOpen = true;
    unawaited(open(context).whenComplete(() => _sheetOpen = false));
  }

  @override
  void dispose() {
    _widgetTaps?.cancel();
    _fade.dispose();
    super.dispose();
  }

  // Hide only when a list has really scrolled down (it can scroll and is past the
  // top); any scroll up, or being back at the top, shows the bar again.
  bool _onScroll(ScrollUpdateNotification n) {
    final m = n.metrics;
    if (m.axis != Axis.vertical || n.depth != 0) return false;
    final delta = n.scrollDelta ?? 0;
    if (delta > 2 && m.pixels > 40 && m.maxScrollExtent > 0 && _navVisible) {
      setState(() {
        _navVisible = false;
        _dialOpen = false;
      });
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
          child: FadeTransition(
            opacity: _eased,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.018), end: Offset.zero)
                  .animate(_eased),
              child: IndexedStack(index: _tab, children: [
                HomeScreen(onViewAll: () => _go(1)),
                const TransactionsScreen(),
                const DashboardScreen(),
                const MoreScreen(),
              ]),
            ),
          ),
        ),
        // Dims the screen while the speed-dial is open; a tap anywhere closes it.
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !_dialOpen,
            child: GestureDetector(
              onTap: () => setState(() => _dialOpen = false),
              child: AnimatedOpacity(
                opacity: _dialOpen ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: const ColoredBox(color: Color(0xB0000000)),
              ),
            ),
          ),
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
                onAdd: () => setState(() => _dialOpen = !_dialOpen),
                addOpen: _dialOpen,
                items: const [
                  (SolarIconsBold.home2, 'Home'),
                  (SolarIconsBold.billList, 'Transactions'),
                  (SolarIconsBold.pieChart2, 'Dashboard'),
                  (SolarIconsBold.tuning, 'More'),
                ],
              ),
            ),
          ),
        ),
        // The two ways to add, fanned out above the + button.
        Positioned(
          right: 16,
          bottom: 14 + MediaQuery.of(context).padding.bottom + 64 + 14,
          child: IgnorePointer(
            ignoring: !_dialOpen,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _DialChip(
                      open: _dialOpen,
                      delay: 60,
                      icon: SolarIconsBold.stars,
                      color: AppColors.accent,
                      label: 'Smart entry',
                      onTap: () => _add(showTypeEntry)),
                  const SizedBox(height: 10),
                  _DialChip(
                      open: _dialOpen,
                      delay: 0,
                      icon: SolarIconsBold.penNewSquare,
                      color: const Color(0xFFFEA86B),
                      label: 'Manual entry',
                      onTap: () => _add(showManualEntry)),
                ]),
          ),
        ),
      ]),
    );
  }
}

/// One option of the speed-dial: slides up and fades in.
class _DialChip extends StatelessWidget {
  const _DialChip(
      {required this.open,
      required this.delay,
      required this.icon,
      required this.color,
      required this.label,
      required this.onTap});
  final bool open;
  final int delay; // ms; the nearer chip arrives first
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Duration(milliseconds: 180 + delay);
    return AnimatedSlide(
      offset: open ? Offset.zero : const Offset(0, 0.6),
      duration: d,
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: open ? 1 : 0,
        duration: d,
        child: Pressable(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
            decoration: BoxDecoration(
              color: const Color(0xFF14151E),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: AppColors.glass(0.16)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w500)),
              const SizedBox(width: 12),
              IconTile(icon: icon, color: color, size: 40),
            ]),
          ),
        ),
      ),
    );
  }
}
