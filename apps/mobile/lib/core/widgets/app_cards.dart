import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_dimensions.dart';
import '../constants/app_spacing.dart';

class AppCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? backgroundColor;
  final Gradient? gradient;
  final List<BoxShadow>? boxShadow;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.borderColor,
    this.backgroundColor,
    this.gradient,
    this.boxShadow,
  });

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onTap == null || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final isClickable = widget.onTap != null;
    final resolvedBorder = widget.borderColor ??
        (isClickable
            ? AppColors.primary.withValues(alpha: 0.22)
            : AppColors.border);

    final decoration = BoxDecoration(
      color: widget.gradient == null
          ? (widget.backgroundColor ?? AppColors.surface)
          : null,
      gradient: widget.gradient,
      borderRadius: AppDimensions.roundedLarge,
      border: widget.gradient != null && widget.borderColor == null
          ? null
          : Border.all(color: resolvedBorder, width: isClickable ? 1.3 : 1.0),
      boxShadow: widget.boxShadow ??
          [
            BoxShadow(
              color: isClickable
                  ? AppColors.primaryDark.withValues(alpha: 0.07)
                  : AppColors.primaryDark.withValues(alpha: 0.04),
              blurRadius: isClickable ? 16 : 12,
              offset: Offset(0, isClickable ? 5 : 3),
            ),
          ],
    );

    final content = Container(
      padding: widget.padding ?? AppSpacing.cardPadding,
      decoration: decoration,
      child: widget.child,
    );

    if (!isClickable) {
      return content;
    }

    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          borderRadius: AppDimensions.roundedLarge,
          child: Ink(
            decoration: decoration,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: AppDimensions.roundedLarge,
              splashColor: AppColors.primary.withValues(alpha: 0.12),
              highlightColor: AppColors.primary.withValues(alpha: 0.05),
              child: Padding(
                padding: widget.padding ?? AppSpacing.cardPadding,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final bool solid;

  const AppBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.solid = false,
  });

  factory AppBadge.success({required String label, IconData? icon, bool solid = false}) {
    return AppBadge(label: label, color: AppColors.success, icon: icon, solid: solid);
  }

  factory AppBadge.pending({required String label, IconData? icon, bool solid = false}) {
    return AppBadge(label: label, color: AppColors.warning, icon: icon, solid: solid);
  }

  factory AppBadge.error({required String label, IconData? icon, bool solid = false}) {
    return AppBadge(label: label, color: AppColors.error, icon: icon, solid: solid);
  }

  factory AppBadge.neutral({required String label, IconData? icon, bool solid = false}) {
    return AppBadge(label: label, color: AppColors.textSecondary, icon: icon, solid: solid);
  }

  @override
  Widget build(BuildContext context) {
    final bg = solid ? color : color.withValues(alpha: 0.12);
    final fg = solid ? Colors.white : color;
    final border = solid ? color : color.withValues(alpha: 0.28);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppDimensions.roundedPill,
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
