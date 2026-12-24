import 'package:flutter/material.dart';

import '../theme.dart';

/// A dark rounded card like the ones in idea.html.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? background;
  final Color? borderColor;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.background,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background ?? AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor ?? AppColors.border),
      ),
      child: child,
    );
  }
}

/// Small rounded pill chip.
class PillChip extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final IconData? icon;
  final Color? color;

  const PillChip({
    super.key,
    required this.label,
    this.onTap,
    this.selected = false,
    this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.bg : (color ?? AppColors.muted);
    return Material(
      color: selected ? AppColors.text : AppColors.bg,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? AppColors.text : AppColors.border),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: fg),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.bg : (color ?? AppColors.muted),
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small emerald badge, e.g. "Private & Local AI".
class TagBadge extends StatelessWidget {
  final String label;

  const TagBadge(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.emerald.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.emerald.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.emerald,
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
