import 'package:flutter/material.dart';

/// Shrinks a little while pressed, so taps feel physical.
/// (Not for widgets that already have a ripple: the two would fight.)
class Pressable extends StatefulWidget {
  const Pressable(
      {super.key, required this.child, required this.onTap, this.scale = 0.94});
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

/// Fades in and slides up once when it first appears; a higher [index] starts a
/// little later, so a column of cards arrives one after another.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    final wait = 70 * index;
    final total = 380 + wait;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(wait / total, 1, curve: Curves.easeOutCubic),
      builder: (_, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 14), child: c),
      ),
      child: child,
    );
  }
}

/// Which bottom tab is showing (RootShell sets it), so a tab can replay its
/// entrance animation when you come back to it.
final ValueNotifier<int> currentTab = ValueNotifier<int>(0);

/// Draws [child] in with a clockwise sweep (like a ring being drawn), once per
/// new key. Once finished it is just the child again, with no extra layer.
class SweepReveal extends StatelessWidget {
  const SweepReveal({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeInOutCubic,
        child: child,
        builder: (context, t, child) {
          if (t >= 1) return child!;
          return ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => SweepGradient(
              // 0 is 3 o'clock, where the first slice starts; angles grow clockwise.
              stops: [0, t, (t + 0.002).clamp(0.0, 1.0), 1],
              colors: const [
                Colors.white,
                Colors.white,
                Colors.transparent,
                Colors.transparent
              ],
            ).createShader(rect),
            child: child,
          );
        },
      );
}
