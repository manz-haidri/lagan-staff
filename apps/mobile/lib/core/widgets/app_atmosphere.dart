import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Soft lime-mint top radial glow inspired by modern botanical/lime UI themes.
/// Purely decorative backdrop; never alters layout or widget positions.
class AppAuraBackdrop extends StatelessWidget {
  final Widget child;
  final bool showTopGlow;

  const AppAuraBackdrop({
    super.key,
    required this.child,
    this.showTopGlow = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!showTopGlow) return child;

    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.28, 1.0],
                colors: [
                  AppColors.limeGlow.withValues(alpha: 0.42),
                  AppColors.primaryTint.withValues(alpha: 0.35),
                  AppColors.background,
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Circular crisp white surface icon button for AppBar actions / back buttons,
/// keeping exact placement while feeling visibly tactile and clickable.
class AppCircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? iconColor;
  final double size;

  const AppCircleIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.iconColor,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    final button = Container(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IconButton(
        icon: Icon(icon, size: size, color: iconColor ?? AppColors.textPrimary),
        tooltip: tooltip,
        onPressed: onPressed,
        constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
        padding: EdgeInsets.zero,
      ),
    );

    return button;
  }
}
