import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/localization/app_strings.dart';
import '../presentation/owner_jobs_notifier.dart';

/// Displays a compact live badge on owner job cards showing interested applicants.
class JobApplicantsPill extends ConsumerWidget {
  const JobApplicantsPill({
    super.key,
    required this.jobId,
    this.isPublishedOrActive = true,
  });

  final String jobId;
  final bool isPublishedOrActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isPublishedOrActive) return const SizedBox.shrink();

    final strings = ref.watch(stringsProvider);
    final applicantsAsync = ref.watch(applicantsProvider(jobId));
    final applicants = applicantsAsync.asData?.value;
    if (applicants == null || applicants.isEmpty) {
      return const SizedBox.shrink();
    }

    final pendingCount =
        applicants.where((a) => a.bookingStatus == null).length;
    final hasPending = pendingCount > 0;
    final isHindi = strings.language == AppLanguage.hindi;

    final label = hasPending
        ? (isHindi ? '$pendingCount इच्छुक' : '$pendingCount Interested')
        : (isHindi
            ? '${applicants.length} आवेदन'
            : '${applicants.length} Applied');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: hasPending ? AppColors.warningBg : AppColors.primaryTint,
        borderRadius: AppDimensions.roundedPill,
        border: Border.all(
          color: hasPending
              ? AppColors.warningBorder
              : AppColors.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hasPending
                ? Icons.person_add_alt_1_rounded
                : Icons.people_alt_rounded,
            size: 13,
            color: hasPending ? AppColors.warningDark : AppColors.primaryDark,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color:
                  hasPending ? AppColors.warningDark : AppColors.primaryDark,
            ),
          ),
        ],
      ),
    );
  }
}
