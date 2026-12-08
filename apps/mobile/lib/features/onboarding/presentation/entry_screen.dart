import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/widgets/app_atmosphere.dart';
import '../../../core/widgets/app_brand_logo.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_cards.dart';

class EntryScreen extends StatefulWidget {
  const EntryScreen({super.key});

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  bool _isCheckingConnection = false;
  String _connectionStatus = 'Initialized (Supabase Client Ready)';

  Future<void> _checkReachability() async {
    setState(() => _isCheckingConnection = true);
    final isReachable = await SupabaseService.checkEndpointReachability();
    if (mounted) {
      setState(() {
        _isCheckingConnection = false;
        _connectionStatus = isReachable
            ? 'Endpoint Reachable (ap-south-1 Connected)'
            : 'Unreachable (Check Internet or Supabase URL)';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: AppAuraBackdrop(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: AppSpacing.pagePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSpacing.vLg,

                // Brand Hero
                const Center(
                  child: AppBrandLogo(size: 98),
                ),
                AppSpacing.vMd,
                const Text(
                  'Lagan Staff',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                    letterSpacing: -0.5,
                  ),
                ),
                AppSpacing.vXs,
                const Text(
                  'स्टाफिंग नेटवर्क',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                AppSpacing.vXl,

                // Supabase BaaS Connection Indicator Card
                AppCard(
                  padding: const EdgeInsets.all(14),
                  borderColor: AppColors.primary.withValues(alpha: 0.22),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryDark.withValues(alpha: 0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: SupabaseService.isInitialized
                              ? AppColors.primaryTint
                              : AppColors.warningBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.cloud_done_rounded,
                          size: 20,
                          color: SupabaseService.isInitialized
                              ? AppColors.success
                              : AppColors.warning,
                        ),
                      ),
                      AppSpacing.hMd,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Supabase BaaS Configuration',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _connectionStatus,
                              style: TextStyle(
                                fontSize: 11,
                                color: SupabaseService.isInitialized
                                    ? AppColors.success
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: IconButton(
                          icon: _isCheckingConnection
                              ? const SizedBox(
                                  height: 16,
                                  width: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(
                                  Icons.refresh_rounded,
                                  size: 18,
                                  color: AppColors.primaryMid,
                                ),
                          onPressed: _checkReachability,
                          tooltip: 'Test Endpoint Reachability',
                          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                          padding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.vXl,

                // Section: Role-Based Module Experiences (Phase 1 Prototypes)
                const Text(
                  'Role-Based Experiences (Phase 1)',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                AppSpacing.vSm,

                // Option 1: Worker Module
                AppCard(
                  onTap: () => context.push('/worker/dashboard'),
                  borderColor: AppColors.primary.withValues(alpha: 0.30),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: AppColors.primaryDark.withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.primaryLight,
                              AppColors.primary,
                              AppColors.primaryMid,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.28),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.handshake_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      AppSpacing.hMd,
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Worker Module Experience',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'वेटर, कैटरिंग हेल्पर, सफाईकर्मी अनुभव',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: AppColors.primaryTint,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.vMd,

                // Option 2: Owner Module
                AppCard(
                  onTap: () => context.push('/owner/dashboard'),
                  borderColor: AppColors.accent.withValues(alpha: 0.36),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accent.withValues(alpha: 0.14),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: AppColors.primaryDark.withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFFFBBF24),
                              AppColors.accent,
                              AppColors.warning,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.30),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.storefront_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      AppSpacing.hMd,
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Owner Module Experience',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.warningDark,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'मैरिज लॉन, कैटरर, टेंट हाउस मालिक अनुभव',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: AppColors.accentLight,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.warning,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.vXl,

                // Action Buttons
                AppPrimaryButton(
                  label: 'फोन व 4-अंकों का पिन लॉगिन (Phone + PIN Login)',
                  onPressed: () => context.push('/login'),
                ),
                AppSpacing.vMd,
                AppSecondaryButton(
                  label: 'भूमिका चयन (Select Role Screen)',
                  onPressed: () => context.push('/select-role'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
