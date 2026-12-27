import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import '../theme.dart';

/// Shown while the app boots: the mark fades and scales in, a thin bar says "working".
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, t, child) => Opacity(
                    opacity: t,
                    child:
                        Transform.scale(scale: 0.86 + 0.14 * t, child: child),
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(34),
                        border: Border.all(color: AppColors.glass(0.16)),
                        gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.glass(0.16),
                              AppColors.glass(0.04)
                            ]),
                        boxShadow: [
                          BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.28),
                              blurRadius: 48,
                              spreadRadius: 2),
                        ],
                      ),
                      child: const Icon(SolarIconsBold.wallet2,
                          size: 50, color: AppColors.ink),
                    ),
                    const SizedBox(height: 28),
                    const Text('Money Manager',
                        style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w300,
                            letterSpacing: -0.8)),
                    const SizedBox(height: 6),
                    const Text('Type it. We file it.',
                        style: TextStyle(color: AppColors.muted, fontSize: 15)),
                  ]),
                ),
              ),
            ),
            const Text('Private · works offline',
                style: TextStyle(color: AppColors.faint, fontSize: 12)),
            const SizedBox(height: 14),
            SizedBox(
              width: 120,
              child: LinearProgressIndicator(
                minHeight: 2,
                borderRadius: BorderRadius.circular(2),
                color: AppColors.ink,
                backgroundColor: AppColors.glass(0.08),
              ),
            ),
            const SizedBox(height: 40),
          ]),
        ),
      );
}
