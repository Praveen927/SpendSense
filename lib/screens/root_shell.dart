import 'package:flutter/material.dart';

import '../state/app_controller.dart';
import '../theme.dart';
import 'analytics_screen.dart';
import 'ask_screen.dart';
import 'home_screen.dart';
import 'model_setup_screen.dart';
import 'settings_screen.dart';

/// Shows the model download screen first, then the 4-tab app shell.
class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final controller = AppController.instance;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.ready) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!controller.modelInstalled && !controller.skippedModelSetup) {
          return const ModelSetupScreen();
        }
        return Scaffold(
          body: IndexedStack(
            index: _index,
            children: const [
              HomeScreen(),
              AskScreen(),
              AnalyticsScreen(),
              SettingsScreen(),
            ],
          ),
          bottomNavigationBar: _BottomDock(
            index: _index,
            onChanged: (i) => setState(() => _index = i),
          ),
        );
      },
    );
  }
}

class _BottomDock extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;

  const _BottomDock({required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.home_rounded, 'Home'),
      (Icons.auto_awesome, 'Insights/Ask'),
      (Icons.bar_chart_rounded, 'Analytics'),
      (Icons.settings_outlined, 'Settings'),
    ];
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.cardAlt.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          boxShadow: const [
            BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 8)),
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onChanged(i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: i == index
                          ? Colors.white.withValues(alpha: 0.15)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          items[i].$1,
                          size: 19,
                          color: i == index ? AppColors.text : AppColors.muted,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          items[i].$2,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                            color: i == index ? AppColors.text : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
