import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../utils/currency.dart';
import '../theme.dart';
import 'motion.dart';
import 'package:solar_icons/solar_icons.dart';

/// Navy-to-plum backdrop with a few soft colour glows; sits behind every screen.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});
  final Widget child;

  static Widget _glow(Color c, double size, double alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
                colors: [c.withValues(alpha: alpha), c.withValues(alpha: 0)])),
      );

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
              AppColors.bgTop,
              AppColors.bgMid,
              AppColors.bgBottom
            ])),
        child: Stack(children: [
          Positioned(
              top: -140,
              left: -120,
              child: _glow(const Color(0xFF2F5FA8), 420, 0.14)),
          Positioned(
              top: 260,
              right: -200,
              child: _glow(const Color(0xFF1E8C8A), 420, 0.07)),
          Positioned(
              bottom: -120,
              left: -60,
              child: _glow(const Color(0xFF3A4A7A), 460, 0.12)),
          Positioned.fill(child: child),
        ]),
      );
}

/// Glass panel: soft translucent fill, hairline rim, big radius. No backdrop blur:
/// over a smooth gradient it looks the same and costs a lot of GPU time.
class GlassCard extends StatelessWidget {
  const GlassCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(18),
      this.radius = 28,
      this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    Widget box = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: r,
        border: Border.all(color: AppColors.glass(0.09)),
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.glass(0.07), AppColors.glass(0.03)]),
      ),
      child: child,
    );
    if (onTap != null) {
      box = Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: r, onTap: onTap, child: box),
      );
    }
    return ClipRRect(borderRadius: r, child: box);
  }
}

/// Main action: a solid light pill with dark text; greyed out when [onPressed] is null.
class PillButton extends StatelessWidget {
  const PillButton(
      {super.key, required this.label, required this.onPressed, this.icon});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onPressed == null ? 0.4 : 1,
        child: Material(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(30),
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[
                  Icon(icon!, size: 18, color: AppColors.onInk),
                  const SizedBox(width: 6)
                ],
                Text(label,
                    style: const TextStyle(
                        color: AppColors.onInk, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      );
}

/// Filter / tab pill: solid light when selected, glass otherwise.
class PillChip extends StatelessWidget {
  const PillChip(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap,
      this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.ink : AppColors.glass(0.07),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: selected ? AppColors.ink : AppColors.glass(0.10)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon!,
                  size: 16,
                  color: selected ? AppColors.onInk : AppColors.muted),
              const SizedBox(width: 6)
            ],
            Text(label,
                style: TextStyle(
                    color: selected ? AppColors.onInk : AppColors.muted,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
          ]),
        ),
      );
}

/// Round glass icon button (back, menu, search ...).
class RoundButton extends StatelessWidget {
  const RoundButton(
      {super.key, required this.icon, required this.onTap, this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip ?? '',
        child: Pressable(
          onTap: onTap,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.glass(0.08),
                border: Border.all(color: AppColors.glass(0.10))),
            child: Icon(icon, size: 22, color: AppColors.text),
          ),
        ),
      );
}

/// Back button, centred title, balancing gap: the top bar of pushed screens.
class GlassTopBar extends StatelessWidget {
  const GlassTopBar({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Row(children: [
            RoundButton(
                icon: SolarIconsOutline.altArrowLeft,
                tooltip: 'Back',
                onTap: () => Navigator.maybePop(context)),
            Expanded(
                child: Center(
                    child: Text(title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w500)))),
            const SizedBox(width: 48),
          ]),
        ),
      );
}

/// Two-tone page heading: white first line, muted second ("Total Spent / This month").
class TwoToneTitle extends StatelessWidget {
  const TwoToneTitle(this.first, this.second, {super.key});
  final String first, second;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          TextSpan(
              text: '$first\n', style: const TextStyle(color: AppColors.text)),
          TextSpan(
              text: second, style: const TextStyle(color: AppColors.muted)),
        ]),
        style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w400,
            letterSpacing: -1,
            height: 1.1),
      );
}

/// Amount with light-weight whole part and muted decimals: ₹3,480.00
class MoneyText extends StatelessWidget {
  const MoneyText(this.amount,
      {super.key,
      this.size = 28,
      this.color = AppColors.text,
      this.weight = FontWeight.w400});
  final double amount;
  final double size;
  final Color color;
  final FontWeight weight;

  static final _wholeFormats = <String, NumberFormat>{};

  // No begin value: the first build shows the amount at once, and a later change
  // (say, after adding an expense) counts from the old amount to the new one.
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: amount),
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeOutCubic,
        builder: (context, v, child) => _text(v),
      );

  Widget _text(double amount) {
    final cur = currentCurrency;
    final whole = _wholeFormats.putIfAbsent(
        cur.code, () => NumberFormat.decimalPattern(cur.locale));
    final cents = (amount.abs() * 100).round();
    return Text.rich(
      TextSpan(children: [
        TextSpan(
            text:
                '${amount < 0 ? '-' : ''}${cur.symbol}${whole.format(cents ~/ 100)}'),
        if (cur.digits > 0)
          TextSpan(
              text: '.${(cents % 100).toString().padLeft(2, '0')}',
              style: TextStyle(color: color.withValues(alpha: 0.5))),
      ]),
      style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: weight,
          letterSpacing: -size / 30),
    );
  }
}

/// Round (or rounded-square) tinted tile holding an icon.
class IconTile extends StatelessWidget {
  const IconTile(
      {super.key,
      required this.icon,
      required this.color,
      this.size = 44,
      this.round = true});
  final IconData icon;
  final Color color;
  final double size;
  final bool round;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: round ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: round ? null : BorderRadius.circular(size * 0.32),
          color: color.withValues(alpha: 0.16),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Icon(icon, color: color, size: size * 0.48),
      );
}

/// Two separate pieces: a compact dock of filled tab icons on the left (a tinted
/// capsule glides to the active tab) and a big round "+" button on the right.
/// The "+" turns into a "x" while its speed-dial is open ([addOpen]).
/// A blurred, faded band behind them keeps scrolled content from colliding.
class GlassNavBar extends StatelessWidget {
  const GlassNavBar(
      {super.key,
      required this.index,
      required this.onChanged,
      required this.onAdd,
      required this.addOpen,
      required this.items});
  final int index;
  final ValueChanged<int> onChanged;
  final VoidCallback onAdd;
  final bool addOpen;
  final List<(IconData icon, String label)> items; // label is the tooltip

  static const _tab = 60.0; // width of one tab slot (the capsule is narrower)
  static const _capsule = 50.0;
  static const _dock = 62.0;
  static const _action = 64.0;
  static const _move = Duration(milliseconds: 280);

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return SizedBox(
      height: 130 + bottom,
      child: Stack(alignment: Alignment.bottomCenter, children: [
        const Positioned.fill(child: EdgeBlur(top: false)),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 14 + bottom),
          child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [_dockBar(), _addButton()]),
        ),
      ]),
    );
  }

  Widget _dockBar() => Container(
        width: _tab * items.length + 12,
        height: _dock,
        decoration: BoxDecoration(
          color: const Color(0xFF0A0B10),
          borderRadius: BorderRadius.circular(_dock / 2),
          border: Border.all(color: AppColors.glass(0.12)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 22,
                offset: const Offset(0, 10)),
          ],
        ),
        child: Stack(children: [
          AnimatedPositioned(
            duration: _move,
            curve: Curves.easeOutCubic,
            left: 5 + index * _tab + (_tab - _capsule) / 2,
            top: 7,
            width: _capsule,
            height: _dock - 16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: AppColors.accent.withValues(alpha: 0.16),
                border:
                    Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
              ),
            ),
          ),
          Row(children: [
            const SizedBox(width: 5),
            for (var i = 0; i < items.length; i++)
              Tooltip(
                message: items[i].$2,
                child: Pressable(
                  onTap: () => onChanged(i),
                  scale: 0.85,
                  child: SizedBox(
                    width: _tab,
                    height: _dock - 2,
                    child: AnimatedScale(
                      scale: i == index ? 1.12 : 1,
                      duration: _move,
                      curve: Curves.easeOutBack,
                      child: TweenAnimationBuilder<Color?>(
                        tween: ColorTween(
                            end: i == index
                                ? AppColors.accent
                                : AppColors.faint),
                        duration: _move,
                        builder: (context, c, child) =>
                            Icon(items[i].$1, size: 25, color: c),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ]),
      );

  Widget _addButton() => Tooltip(
        message: addOpen ? 'Close' : 'Add expense',
        child: Pressable(
          onTap: onAdd,
          scale: 0.9,
          child: Container(
            width: _action,
            height: _action,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.pastel,
              boxShadow: [
                BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.45),
                    blurRadius: 22,
                    offset: const Offset(0, 8)),
              ],
            ),
            child: Center(
              child: AnimatedRotation(
                turns: addOpen ? 0.125 : 0, // + turns into x
                duration: _move,
                curve: Curves.easeOutBack,
                child: const _PlusMark(),
              ),
            ),
          ),
        ),
      );
}

/// A bold plus with rounded ends, drawn so its arms are even and crisp
/// (the font plus looks thin next to the filled tab icons).
class _PlusMark extends StatelessWidget {
  const _PlusMark();
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 26,
        height: 26,
        child: Stack(alignment: Alignment.center, children: [
          for (final horizontal in [true, false])
            Container(
              width: horizontal ? 26 : 5.5,
              height: horizontal ? 5.5 : 26,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(3),
                // A faint shadow keeps the white readable on the light blue.
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 4,
                      offset: const Offset(0, 1)),
                ],
              ),
            ),
        ]),
      );
}

/// Progressive blur along the top or bottom edge: thin strips whose blur grows
/// towards the edge (a gradient mask cannot fade a backdrop blur), under a soft
/// colour fade. Content scrolling under it blurs out instead of cutting off.
class EdgeBlur extends StatelessWidget {
  const EdgeBlur({super.key, required this.top, this.strength = 1});
  final bool top;
  final double strength; // 1 = full blur; lower is subtler
  static const _strips = 12;
  static const _maxSigma = 12.0;

  // Quadratic ease: the strip furthest from the edge is ~0, so the blur fades in without a visible start line.
  static double _sigma(int i) =>
      _maxSigma * math.pow(1 - i / _strips, 2) + 0.02;

  @override
  Widget build(BuildContext context) {
    final solid = top ? Alignment.topCenter : Alignment.bottomCenter;
    final clear = top ? Alignment.bottomCenter : Alignment.topCenter;
    // Strip 0 is at the edge (strongest); the last one is barely blurred.
    final strips = [
      for (var i = 0; i < _strips; i++)
        Expanded(
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(
                  sigmaX: _sigma(i) * strength, sigmaY: _sigma(i) * strength),
              child: const SizedBox.expand(),
            ),
          ),
        ),
    ];
    return IgnorePointer(
      child: Stack(fit: StackFit.expand, children: [
        Column(children: top ? strips : strips.reversed.toList()),
        DecoratedBox(
          decoration: BoxDecoration(
              gradient: LinearGradient(begin: solid, end: clear, stops: const [
            0,
            0.4,
            0.75,
            1
          ], colors: [
            AppColors.bgTop.withValues(alpha: 0.7 * strength),
            AppColors.bgTop.withValues(alpha: 0.3 * strength),
            AppColors.bgTop.withValues(alpha: 0.07 * strength),
            AppColors.bgTop.withValues(alpha: 0),
          ])),
        ),
      ]),
    );
  }
}
