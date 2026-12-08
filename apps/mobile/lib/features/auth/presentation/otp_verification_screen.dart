import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/localization/language_selector_widget.dart';
import '../../../core/utils/auth_helpers.dart';
import '../../../core/widgets/app_buttons.dart';
import '../models/user_profile.dart';
import 'auth_notifier.dart';
import 'auth_state.dart';

class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({super.key});

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final _otpController = TextEditingController();
  final _otpFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _otpFocusNode.addListener(_onFocusOrTextChange);
  }

  void _onFocusOrTextChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _otpFocusNode.removeListener(_onFocusOrTextChange);
    _otpFocusNode.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _handleVerify() async {
    final notifier = ref.read(authNotifierProvider.notifier);
    final success = await notifier.verifyOtp(_otpController.text.trim());

    if (success && mounted) {
      final userProfile = ref.read(authNotifierProvider).userProfile;
      final role = userProfile?.primaryRole;

      if (role == null) {
        context.go('/select-role');
      } else if (role == AppUserRole.worker) {
        context.go('/worker/home');
      } else if (role == AppUserRole.owner) {
        context.go('/owner/home');
      } else if (role == AppUserRole.admin) {
        context.go('/access-denied');
      }
    }
  }

  String _formatTimer(int totalSeconds) {
    final secs = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = (secs ~/ 60).toString().padLeft(2, '0');
    final rem = (secs % 60).toString().padLeft(2, '0');
    return '$mins:$rem';
  }

  @override
  Widget build(BuildContext context) {
    final uiState = ref.watch(authNotifierProvider);
    final strings = ref.watch(stringsProvider);
    final phoneDisplay = AuthHelpers.extractPhoneDisplay(uiState.phone ?? '');
    final otpText = _otpController.text;
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top Curved Green Backdrop + Hero Mascot Illustration
                    SizedBox(
                      height: 318 + topInset,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _CurvedGreenBackdropPainter(),
                            ),
                          ),
                          // Top Navigation Row (Back Arrow + Language Selector)
                          Positioned(
                            top: topInset + 8,
                            left: 12,
                            right: 12,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.arrow_back_rounded,
                                    color: AppColors.primaryDark,
                                    size: 26,
                                  ),
                                  onPressed: () => context.pop(),
                                ),
                                const LanguageSelectorButton(),
                              ],
                            ),
                          ),
                          // Centered Green Vector Mascot
                          Positioned(
                            top: topInset + 46,
                            left: 0,
                            right: 0,
                            bottom: 16,
                            child: Center(
                              child: SizedBox(
                                width: 220,
                                height: 220,
                                child: CustomPaint(
                                  painter: _GreenOtpMascotPainter(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Lower White Content Area
                    Expanded(
                      child: SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                strings.otpVerificationTitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 10),
                              RichText(
                                textAlign: TextAlign.center,
                                text: TextSpan(
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: AppColors.textSecondary,
                                    height: 1.45,
                                  ),
                                  children: [
                                    TextSpan(text: strings.otpSendPrefix),
                                    TextSpan(
                                      text: strings.otpMobileHighlight,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '+91 - $phoneDisplay',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              const SizedBox(height: 28),

                              // 4 Circular OTP Bubbles with Transparent TextField Overlay
                              SizedBox(
                                height: 60,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: List.generate(4, (index) {
                                        final hasChar = index < otpText.length;
                                        final isActiveSlot =
                                            _otpFocusNode.hasFocus &&
                                                (index == otpText.length ||
                                                    (otpText.length == 4 &&
                                                        index == 3));
                                        final char =
                                            hasChar ? otpText[index] : '';

                                        return Padding(
                                          padding: EdgeInsets.only(
                                            right: index < 3 ? 14 : 0,
                                          ),
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                                milliseconds: 140),
                                            width: 56,
                                            height: 56,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: hasChar
                                                  ? AppColors.primaryTint
                                                  : const Color(0xFFF3F6F1),
                                              border: Border.all(
                                                color: isActiveSlot || hasChar
                                                    ? AppColors.primary
                                                    : AppColors.primary
                                                        .withValues(
                                                            alpha: 0.45),
                                                width: isActiveSlot ? 2.2 : 1.5,
                                              ),
                                              boxShadow: isActiveSlot
                                                  ? [
                                                      BoxShadow(
                                                        color: AppColors.primary
                                                            .withValues(
                                                                alpha: 0.16),
                                                        blurRadius: 10,
                                                        offset:
                                                            const Offset(0, 3),
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                            child: Text(
                                              char,
                                              style: const TextStyle(
                                                fontSize: 21,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.primaryDark,
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                    ),
                                    Positioned.fill(
                                      child: Opacity(
                                        opacity: 0.0,
                                        child: TextField(
                                          controller: _otpController,
                                          focusNode: _otpFocusNode,
                                          keyboardType: TextInputType.number,
                                          maxLength: 4,
                                          autofillHints: const [
                                            AutofillHints.oneTimeCode
                                          ],
                                          showCursor: false,
                                          enableInteractiveSelection: false,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                            LengthLimitingTextInputFormatter(4),
                                          ],
                                          onChanged: (_) => setState(() {}),
                                          onSubmitted: (_) => _handleVerify(),
                                          decoration: const InputDecoration(
                                            counterText: '',
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            fillColor: Colors.transparent,
                                            filled: false,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),

                              // Countdown Timer (e.g., 00:45 / 00:00)
                              Text(
                                _formatTimer(uiState.resendCooldownSeconds),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Resend OTP Row ("Didn't receive OTP ? Resend OTP")
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    strings.didNotReceiveOtpPrompt,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: uiState.canResendOtp
                                        ? () {
                                            ref
                                                .read(authNotifierProvider
                                                    .notifier)
                                                .resendOtp();
                                          }
                                        : null,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                        horizontal: 2,
                                      ),
                                      child: Text(
                                        strings.resendOtp,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: uiState.canResendOtp
                                              ? AppColors.primary
                                              : AppColors.textMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              if (uiState.errorMessage != null) ...[
                                AppSpacing.vMd,
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        AppColors.error.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.error
                                          .withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.error_outline_rounded,
                                        size: 18,
                                        color: AppColors.error,
                                      ),
                                      AppSpacing.hSm,
                                      Expanded(
                                        child: Text(
                                          uiState.errorMessage!,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.error,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              const Spacer(),
                              const SizedBox(height: 24),

                              // Bottom Full-Width Green Submit Button
                              AppPrimaryButton(
                                label: strings.submitOtpLabel,
                                backgroundColor: otpText.length == 4
                                    ? AppColors.primary
                                    : const Color(0xFF93D984),
                                isLoading:
                                    uiState.status == AuthStatus.loading,
                                onPressed: _handleVerify,
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Paints the soft pastel mint-green curved dome backdrop with overlapping
/// soft lime circles matching the reference composition.
class _CurvedGreenBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final domePath = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.72)
      ..quadraticBezierTo(w * 0.5, h * 1.04, 0, h * 0.72)
      ..close();

    canvas.save();
    canvas.clipPath(domePath);

    // Base soft mint tint
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = AppColors.primaryTint,
    );

    // Top-right soft lime accent circle
    canvas.drawCircle(
      Offset(w * 0.88, h * 0.22),
      w * 0.34,
      Paint()..color = AppColors.limeGlow.withValues(alpha: 0.65),
    );

    // Center soft glow circle behind mascot
    canvas.drawCircle(
      Offset(w * 0.48, h * 0.54),
      w * 0.32,
      Paint()..color = AppColors.limeGlow.withValues(alpha: 0.45),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Vector green mascot illustration matching the reference character silhouette
/// and lightning spark accents in LaganStaff's green palette.
class _GreenOtpMascotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final cx = size.width / 2;
    final cy = size.height / 2 + s * 0.04;

    final greenFill = Paint()..color = AppColors.primary;
    final greenHighlight = Paint()..color = AppColors.primaryLight;
    final darkCharcoal = Paint()..color = AppColors.primaryDark;
    final whitePaint = Paint()..color = Colors.white;

    // 1. Antenna stem & tip
    canvas.drawLine(
      Offset(cx - s * 0.02, cy - s * 0.34),
      Offset(cx - s * 0.04, cy - s * 0.42),
      Paint()
        ..color = AppColors.primaryDark
        ..strokeWidth = s * 0.015
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(cx - s * 0.045, cy - s * 0.43),
      s * 0.024,
      darkCharcoal,
    );

    // 2. Left arm (curved down) & C-claw
    final leftArm = Path()
      ..moveTo(cx - s * 0.16, cy + s * 0.01)
      ..quadraticBezierTo(
          cx - s * 0.33, cy + s * 0.08, cx - s * 0.25, cy + s * 0.27);
    canvas.drawPath(
      leftArm,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.068
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx - s * 0.22, cy + s * 0.31),
        width: s * 0.12,
        height: s * 0.12,
      ),
      math.pi * 0.65,
      math.pi * 1.45,
      false,
      Paint()
        ..color = AppColors.primaryDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.044
        ..strokeCap = StrokeCap.round,
    );

    // 3. Right arm (raised waving) & C-claw
    final rightArm = Path()
      ..moveTo(cx + s * 0.16, cy + s * 0.01)
      ..quadraticBezierTo(
          cx + s * 0.31, cy - s * 0.01, cx + s * 0.29, cy - s * 0.14);
    canvas.drawPath(
      rightArm,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.068
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx + s * 0.29, cy - s * 0.19),
        width: s * 0.12,
        height: s * 0.12,
      ),
      -math.pi * 0.15,
      math.pi * 1.35,
      false,
      Paint()
        ..color = AppColors.primaryDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.044
        ..strokeCap = StrokeCap.round,
    );

    // 4. Rounded Torso
    final torsoPath = Path()
      ..moveTo(cx - s * 0.17, cy - s * 0.02)
      ..lineTo(cx + s * 0.17, cy - s * 0.02)
      ..quadraticBezierTo(
          cx + s * 0.15, cy + s * 0.28, cx, cy + s * 0.30)
      ..quadraticBezierTo(
          cx - s * 0.15, cy + s * 0.28, cx - s * 0.17, cy - s * 0.02)
      ..close();
    canvas.drawPath(torsoPath, greenFill);

    // Dark Collar Disc
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, cy - s * 0.02),
        width: s * 0.38,
        height: s * 0.085,
      ),
      darkCharcoal,
    );

    // Chest Screen Panel
    final chestRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx + s * 0.01, cy + s * 0.14),
        width: s * 0.17,
        height: s * 0.11,
      ),
      Radius.circular(s * 0.028),
    );
    canvas.drawRRect(chestRect, darkCharcoal);

    // Subtle check/wave lines on chest screen
    canvas.drawLine(
      Offset(cx - s * 0.045, cy + s * 0.14),
      Offset(cx - s * 0.005, cy + s * 0.17),
      Paint()
        ..color = AppColors.primaryLight
        ..strokeWidth = s * 0.018
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(cx - s * 0.005, cy + s * 0.17),
      Offset(cx + s * 0.065, cy + s * 0.11),
      Paint()
        ..color = AppColors.primaryLight
        ..strokeWidth = s * 0.018
        ..strokeCap = StrokeCap.round,
    );

    // 5. Head Dome (tilted slightly like reference)
    canvas.save();
    canvas.translate(cx, cy - s * 0.20);
    canvas.rotate(-0.10);

    final headRect = RRect.fromRectAndCorners(
      Rect.fromCenter(center: Offset.zero, width: s * 0.31, height: s * 0.25),
      topLeft: Radius.circular(s * 0.15),
      topRight: Radius.circular(s * 0.15),
      bottomLeft: Radius.circular(s * 0.08),
      bottomRight: Radius.circular(s * 0.08),
    );
    canvas.drawRRect(headRect, greenFill);

    // White Visor
    final visorRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(0, s * 0.005),
        width: s * 0.20,
        height: s * 0.105,
      ),
      Radius.circular(s * 0.05),
    );
    canvas.drawRRect(visorRect, whitePaint);

    // Friendly Eyes + Smile inside Visor
    canvas.drawCircle(Offset(-s * 0.042, 0), s * 0.016, darkCharcoal);
    canvas.drawCircle(Offset(s * 0.042, 0), s * 0.016, darkCharcoal);
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(0, s * 0.02),
        width: s * 0.048,
        height: s * 0.028,
      ),
      0.15,
      math.pi - 0.3,
      false,
      Paint()
        ..color = darkCharcoal.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.013
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();

    // 6. Lightning Bolt Accents (Top-right green & Mid-left dark green)
    _drawBolt(
      canvas,
      Offset(cx + s * 0.24, cy - s * 0.35),
      s * 0.095,
      greenHighlight,
      0.12,
    );
    _drawBolt(
      canvas,
      Offset(cx - s * 0.27, cy - s * 0.14),
      s * 0.065,
      darkCharcoal,
      -0.25,
    );
  }

  void _drawBolt(
    Canvas canvas,
    Offset center,
    double size,
    Paint paint,
    double angle,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final bolt = Path()
      ..moveTo(size * 0.12, -size * 0.5)
      ..lineTo(-size * 0.28, size * 0.04)
      ..lineTo(size * 0.02, size * 0.04)
      ..lineTo(-size * 0.12, size * 0.5)
      ..lineTo(size * 0.28, -size * 0.04)
      ..lineTo(-size * 0.02, -size * 0.04)
      ..close();
    canvas.drawPath(bolt, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
