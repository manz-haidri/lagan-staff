import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/widgets/app_atmosphere.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_cards.dart';
import '../../../core/widgets/app_navigation.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  int _currentNavIndex = 0;

  final _navItems = const [
    AppNavigationItem(
      label: 'डैशबोर्ड',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
    ),
    AppNavigationItem(
      label: 'नौकरियां',
      icon: Icons.list_alt_outlined,
      selectedIcon: Icons.list_alt_rounded,
    ),
    AppNavigationItem(
      label: 'उपस्थिति',
      icon: Icons.pin_outlined,
      selectedIcon: Icons.pin_rounded,
    ),
    AppNavigationItem(
      label: 'प्रतिष्ठान',
      icon: Icons.storefront_outlined,
      selectedIcon: Icons.storefront_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.limeGlow.withValues(alpha: 0.42),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text('Owner Experience (व्यापारी)'),
        leading: AppCircleIconButton(
          icon: Icons.arrow_back,
          onPressed: () => context.go('/'),
        ),
      ),
      body: AppAuraBackdrop(
        child: SingleChildScrollView(
          padding: AppSpacing.pagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Business Header Card
              AppCard(
                borderColor: AppColors.warningBorder,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white,
                    AppColors.accentLight.withValues(alpha: 0.35),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'राजवाड़ा मैरिज लॉन',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        AppBadge.pending(label: 'पहला काम समीक्षाधीन'),
                      ],
                    ),
                    AppSpacing.vXs,
                    const Text(
                      'लंका, गाजीपुर • मैरिज हॉल / लॉन',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    AppSpacing.vMd,
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.warningBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.warningBorder),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline, size: 16, color: AppColors.warning),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'एडमिन अनुमोदन के बाद आगामी सभी नौकरियां स्वतः प्रकाशित होंगी।',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.warningDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              AppSpacing.vLg,

              // Quick Action: Post New Job
              AppPrimaryButton(
                label: 'नई नौकरी पोस्ट करें (Post Requirement)',
                icon: Icons.add_circle_outline,
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Job creation workflow will be activated in Phase 5.'),
                    ),
                  );
                },
              ),
              AppSpacing.vLg,

              // Live Duty Pass Gate Check-in Section
              const Text(
                'गेट उपस्थिति सत्यापन (Gate 4-Digit PIN Check-In)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              AppSpacing.vSm,
              AppCard(
                borderColor: AppColors.accent,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white,
                    AppColors.accentLight.withValues(alpha: 0.25),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'कार्यकर्ता का 4-अंकों का ड्यूटी पास कोड दर्ज करें:',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    AppSpacing.vSm,
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const Text(
                              '•••• (Enter 4-Digit Code)',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        AppSpacing.hSm,
                        ElevatedButton(
                          onPressed: () {},
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            foregroundColor: AppColors.textPrimary,
                            elevation: 0,
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('सत्यापित करें'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentNavIndex,
        onIndexChanged: (index) => setState(() => _currentNavIndex = index),
        items: _navItems,
      ),
    );
  }
}
