import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Gradient backdrop with soft colour blobs; sits behind every screen.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});
  final Widget child;

  static Widget _blob(Color c, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
                colors: [c.withValues(alpha: 0.22), c.withValues(alpha: 0)])),
      );

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.bgTop, AppColors.bgBottom])),
        child: Stack(children: [
          Positioned(top: -120, right: -100, child: _blob(AppColors.blue, 380)),
          Positioned(bottom: 40, left: -140, child: _blob(AppColors.cyan, 360)),
          Positioned.fill(child: child),
        ]),
      );
}

/// Frosted-glass panel. [blur] off gives a cheap translucent fill for long lists.
class GlassCard extends StatelessWidget {
  const GlassCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.radius = 24,
      this.blur = true,
      this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool blur;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    Widget box = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: r,
        border: Border.all(color: AppColors.glass(0.22), width: 1.5),
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.glass(0.07), AppColors.glass(0.02)]),
      ),
      child: child,
    );
    if (onTap != null) {
      box = Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: r, onTap: onTap, child: box),
      );
    }
    return ClipRRect(
      borderRadius: r,
      child: blur
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: box)
          : box,
    );
  }
}

/// Violet-to-coral pill button; greyed out when [onPressed] is null.
class GradientButton extends StatelessWidget {
  const GradientButton(
      {super.key, required this.label, required this.onPressed, this.icon});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    return Opacity(
      opacity: on ? 1 : 0.4,
      child: DecoratedBox(
        decoration: BoxDecoration(
            gradient: AppColors.accent,
            borderRadius: BorderRadius.circular(30),
            boxShadow: on
                ? [
                    BoxShadow(
                        color: AppColors.blue.withValues(alpha: 0.45),
                        blurRadius: 16,
                        offset: const Offset(0, 6))
                  ]
                : null),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: Colors.white),
                  const SizedBox(width: 6)
                ],
                Text(label,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded tinted tile holding a category icon.
class IconTile extends StatelessWidget {
  const IconTile(
      {super.key, required this.icon, required this.color, this.size = 44});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: color, size: size * 0.5),
      );
}

/// Bottom bar of separate floating glass buttons; the selected one is filled with the gradient.
class GlassNavBar extends StatelessWidget {
  const GlassNavBar(
      {super.key,
      required this.index,
      required this.onChanged,
      required this.items});
  final int index;
  final ValueChanged<int> onChanged;
  final List<(IconData, String)> items;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: GestureDetector(
                  onTap: () => onChanged(i),
                  child: ClipOval(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      // One surface: the gradient (or glass) fills right to the rim.
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: AppColors.glass(0.22), width: 1.5),
                          gradient: i == index
                              ? AppColors.accent
                              : LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                      AppColors.glass(0.07),
                                      AppColors.glass(0.02)
                                    ]),
                        ),
                        child: Icon(items[i].$1,
                            size: 26,
                            color: i == index ? Colors.white : AppColors.muted),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );
}
