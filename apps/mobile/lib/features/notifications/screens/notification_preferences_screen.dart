import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/localization/app_language.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/localization/language_selector_widget.dart';
import '../../../core/widgets/app_atmosphere.dart';
import '../../../core/widgets/app_cards.dart';
import '../presentation/notification_preferences_notifier.dart';

class NotificationPreferencesScreen extends ConsumerWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(stringsProvider);
    final state = ref.watch(notificationPreferencesProvider);
    final notifier = ref.read(notificationPreferencesProvider.notifier);
    final isHindi = strings.language == AppLanguage.hindi;

    ref.listen<NotificationPreferencesState>(notificationPreferencesProvider,
        (previous, next) {
      if (next.errorMessage != null && next.errorMessage != previous?.errorMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            backgroundColor: AppColors.error,
          ),
        );
      } else if (next.successMessage != null &&
          next.successMessage != previous?.successMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.successMessage!),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: Navigator.canPop(context)
            ? AppCircleIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: strings.back,
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null,
        title: Text(
          strings.notificationPreferencesTitle,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        backgroundColor: AppColors.surface,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        actions: const [
          LanguageSelectorButton(),
          SizedBox(width: 8),
        ],
      ),
      body: AppAuraBackdrop(
        child: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : Stack(
                children: [
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Header Guidance Card
                      AppCard(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppColors.primaryTint,
                            AppColors.surface,
                          ],
                        ),
                        borderColor: AppColors.primary.withValues(alpha: 0.25),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primary.withValues(alpha: 0.25),
                                ),
                              ),
                              child: const Icon(Icons.tune_outlined,
                                  color: AppColors.primary, size: 22),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isHindi
                                        ? 'पुश सूचना नियंत्रण'
                                        : 'Push Notification Controls',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isHindi
                                        ? 'चुनें कि आपको किन घटनाओं की सूचनाएं इस फोन पर मिलनी चाहिए। सेटिंग्स तुरंत अपडेट होती हैं।'
                                        : 'Choose which event notifications to receive on this device. Updates sync immediately.',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Section: Category Toggles
                      Text(
                        isHindi ? 'सूचना श्रेणियां' : 'Notification Channels',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 1. New Job Alerts
                      _buildPreferenceTile(
                        icon: Icons.work_outline,
                        iconColor: AppColors.accent,
                        title: isHindi
                            ? 'नए कार्य की सूचनाएं'
                            : 'New Job Alerts',
                        subtitle: isHindi
                            ? 'जब आपकी कार्य श्रेणी या कौशल से संबंधित नया कार्य पोस्ट किया जाए।'
                            : 'When new shifts matching your skills are posted.',
                        value: state.preferences.newJobAlerts,
                        onChanged: (val) => notifier.toggleNewJobAlerts(val),
                      ),
                      const SizedBox(height: 12),

                      // 2. Application Updates
                      _buildPreferenceTile(
                        icon: Icons.assignment_ind_outlined,
                        iconColor: AppColors.primary,
                        title: isHindi
                            ? 'आवेदन अपडेट्स'
                            : 'Application Updates',
                        subtitle: isHindi
                            ? 'कार्यकर्ता आवेदन प्राप्त होने, स्वीकृत होने या अस्वीकृत होने पर सूचना।'
                            : 'Notifications when job applications are received or updated.',
                        value: state.preferences.applicationUpdates,
                        onChanged: (val) => notifier.toggleApplicationUpdates(val),
                      ),
                      const SizedBox(height: 12),

                      // 3. Booking Updates
                      _buildPreferenceTile(
                        icon: Icons.event_available_outlined,
                        iconColor: AppColors.success,
                        title: isHindi
                            ? 'बुकिंग एवं शिफ्ट सूचना'
                            : 'Booking Updates',
                        subtitle: isHindi
                            ? 'शिफ्ट की पुष्टि, बुकिंग निरस्तीकरण या स्थल परिवर्तन पर तत्काल अलर्ट।'
                            : 'Instant alerts for shift confirmations, cancellations, or venue changes.',
                        value: state.preferences.bookingUpdates,
                        onChanged: (val) => notifier.toggleBookingUpdates(val),
                      ),
                      const SizedBox(height: 12),

                      // 4. Shift Reminders
                      _buildPreferenceTile(
                        icon: Icons.alarm,
                        iconColor: AppColors.warning,
                        title: isHindi
                            ? 'ड्यूटी रिमाइंडर'
                            : 'Shift Reminders',
                        subtitle: isHindi
                            ? 'इवेंट/विवाह स्थल पर ड्यूटी शुरू होने से 24 घंटे और 2 घंटे पहले स्मरण।'
                            : 'Reminders 24 hours and 2 hours before the shift begins.',
                        value: state.preferences.shiftReminders,
                        onChanged: (val) => notifier.toggleShiftReminders(val),
                      ),

                      const SizedBox(height: 28),

                      // Important Security/System Note
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.warningBg,
                          borderRadius: AppDimensions.roundedMedium,
                          border: Border.all(color: AppColors.warningBorder),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline,
                                color: AppColors.warning, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                isHindi
                                    ? 'नोट: खाते की सुरक्षा, सत्यापन स्थिति एवं व्यवस्थापक संबंधी आपातकालीन अलर्ट कभी भी बंद नहीं किए जा सकते।'
                                    : 'Note: Account security and emergency administrative alerts cannot be disabled.',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.warningDark,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (state.isSaving)
                    Container(
                      color: Colors.black.withValues(alpha: 0.15),
                      child: const Center(
                        child: CircularProgressIndicator(),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _buildPreferenceTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      borderColor: value ? AppColors.primary.withValues(alpha: 0.28) : AppColors.border,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: AppColors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
