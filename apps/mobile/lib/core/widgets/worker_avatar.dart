import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Displays a circular worker avatar from in-memory bytes or a network/signed URL,
/// falling back cleanly to a person icon while loading or when unavailable.
class WorkerAvatarCircle extends StatelessWidget {
  final Uint8List? imageBytes;
  final String? imageUrl;
  final double radius;
  final Color backgroundColor;
  final Color iconColor;
  final double? iconSize;

  const WorkerAvatarCircle({
    super.key,
    this.imageBytes,
    this.imageUrl,
    this.radius = 44,
    this.backgroundColor = AppColors.primaryTint,
    this.iconColor = AppColors.primaryDark,
    this.iconSize,
  });

  Widget _buildFallback() {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.person_rounded,
        size: iconSize ?? radius * 1.12,
        color: iconColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    final bytes = imageBytes;
    if (bytes != null && bytes.isNotEmpty) {
      return ClipOval(
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildFallback(),
        ),
      );
    }

    final url = imageUrl?.trim();
    if (url != null &&
        (url.startsWith('http://') || url.startsWith('https://'))) {
      return ClipOval(
        child: Container(
          width: size,
          height: size,
          color: backgroundColor,
          child: Image.network(
            url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return _buildFallback();
            },
            errorBuilder: (_, _, _) => _buildFallback(),
          ),
        ),
      );
    }

    return _buildFallback();
  }
}
