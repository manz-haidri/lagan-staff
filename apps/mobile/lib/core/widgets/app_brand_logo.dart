import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Displays the Lagan Staff brand emblem inside a glowing circular badge.
class AppBrandLogo extends StatelessWidget {
  const AppBrandLogo({
    super.key,
    this.size = 96,
    this.onDarkBackground = false,
  });

  final double size;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.background,
        border: Border.all(
          color: onDarkBackground
              ? AppColors.limeGlow.withValues(alpha: 0.75)
              : AppColors.primary.withValues(alpha: 0.35),
          width: onDarkBackground ? 2.2 : 2.0,
        ),
        boxShadow: [
          if (onDarkBackground)
            BoxShadow(
              color: AppColors.limeGlow.withValues(alpha: 0.34),
              blurRadius: 32,
              spreadRadius: 3,
            ),
          BoxShadow(
            color: (onDarkBackground ? AppColors.primaryDark : AppColors.primary)
                .withValues(alpha: onDarkBackground ? 0.35 : 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/lagan_staff_logo.png',
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
