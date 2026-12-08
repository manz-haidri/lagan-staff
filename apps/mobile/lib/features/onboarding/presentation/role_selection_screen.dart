import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/localization/language_selector_widget.dart';
import '../../../core/utils/auth_helpers.dart';
import '../../../core/widgets/app_atmosphere.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_cards.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../../auth/presentation/auth_state.dart';

class RoleSelectionScreen extends ConsumerStatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  ConsumerState<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends ConsumerState<RoleSelectionScreen> {
  final _nameController = TextEditingController();
  String? _selectedRole; // 'worker' or 'owner'

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _handleRoleSubmission() async {
    final role = _selectedRole;
    if (role == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an account type.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final fullName = _nameController.text.trim();
    if (fullName.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your full name (at least 2 characters).'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final notifier = ref.read(authNotifierProvider.notifier);
    final success = await notifier.assignInitialRole(
      role: role,
      fullName: fullName,
    );

    if (success && mounted) {
      if (role == 'worker') {
        context.go('/worker/home');
      } else {
        context.go('/owner/home');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uiState = ref.watch(authNotifierProvider);
    final strings = ref.watch(stringsProvider);
    final phoneDisplay = AuthHelpers.extractPhoneDisplay(uiState.phone ?? '');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(strings.accountTypeTitle),
        actions: [
          const LanguageSelectorButton(),
          AppCircleIconButton(
            icon: Icons.logout_rounded,
            tooltip: strings.signOut,
            onPressed: () async {
              await ref.read(authNotifierProvider.notifier).signOut();
              if (context.mounted) {
                context.go('/login');
              }
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: AppAuraBackdrop(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: AppSpacing.pagePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // User Verified Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: AppDimensions.roundedMedium,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.30),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20),
                      AppSpacing.hSm,
                      Expanded(
                        child: Text(
                          strings.verifiedMobile(phoneDisplay),
                          style: const TextStyle(
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.vLg,

                Text(
                  strings.chooseYourRole,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                AppSpacing.vXs,
                Text(
                  strings.roleSelectionSubtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                AppSpacing.vLg,

                // Name Input Field
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: strings.fullNameLabel,
                    hintText: 'e.g. Ramesh Kumar',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                ),
                AppSpacing.vXl,

                Text(
                  strings.selectAccountType,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                AppSpacing.vMd,

                // Option 1: WORKER Card
                AppCard(
                  onTap: () => setState(() => _selectedRole = 'worker'),
                  padding: const EdgeInsets.all(18),
                  backgroundColor: _selectedRole == 'worker'
                      ? AppColors.primaryTint
                      : AppColors.surface,
                  borderColor: _selectedRole == 'worker'
                      ? AppColors.primary
                      : AppColors.primary.withValues(alpha: 0.22),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(
                        alpha: _selectedRole == 'worker' ? 0.18 : 0.09,
                      ),
                      blurRadius: _selectedRole == 'worker' ? 22 : 16,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: AppColors.primaryDark.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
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
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.28),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.handshake_rounded,
                          size: 30,
                          color: Colors.white,
                        ),
                      ),
                      AppSpacing.hMd,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.workerRoleTitle,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              strings.workerRoleDesc,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _selectedRole == 'worker'
                              ? AppColors.primary.withValues(alpha: 0.14)
                              : AppColors.surfaceMuted,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _selectedRole == 'worker'
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked,
                          color: _selectedRole == 'worker'
                              ? AppColors.primary
                              : AppColors.primary.withValues(alpha: 0.55),
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.vMd,

                // Option 2: OWNER Card
                AppCard(
                  onTap: () => setState(() => _selectedRole = 'owner'),
                  padding: const EdgeInsets.all(18),
                  backgroundColor: _selectedRole == 'owner'
                      ? AppColors.accentLight.withValues(alpha: 0.70)
                      : AppColors.surface,
                  borderColor: _selectedRole == 'owner'
                      ? AppColors.accent
                      : AppColors.accent.withValues(alpha: 0.26),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accent.withValues(
                        alpha: _selectedRole == 'owner' ? 0.20 : 0.10,
                      ),
                      blurRadius: _selectedRole == 'owner' ? 22 : 16,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: AppColors.primaryDark.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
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
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.30),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.storefront_rounded,
                          size: 30,
                          color: Colors.white,
                        ),
                      ),
                      AppSpacing.hMd,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.ownerRoleTitle,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.warningDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              strings.ownerRoleDesc,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _selectedRole == 'owner'
                              ? AppColors.accent.withValues(alpha: 0.16)
                              : AppColors.accentLight.withValues(alpha: 0.65),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _selectedRole == 'owner'
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked,
                          color: _selectedRole == 'owner'
                              ? AppColors.warning
                              : AppColors.accent.withValues(alpha: 0.65),
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ),

                // Error banner if any
                if (uiState.errorMessage != null) ...[
                  AppSpacing.vLg,
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 18, color: AppColors.error),
                        AppSpacing.hSm,
                        Expanded(
                          child: Text(
                            uiState.errorMessage!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.error,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                AppSpacing.vXxl,

                // Submit & Proceed Button
                AppPrimaryButton(
                  label: strings.saveAndContinue,
                  isLoading: uiState.status == AuthStatus.loading,
                  onPressed: _handleRoleSubmission,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
