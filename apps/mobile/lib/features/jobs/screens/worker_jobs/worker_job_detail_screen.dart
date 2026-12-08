import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/widgets/app_atmosphere.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_loaders.dart';
import '../../models/job_model.dart';
import '../../data/job_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../presentation/owner_jobs_notifier.dart';

class WorkerJobDetailScreen extends ConsumerWidget {
  final String jobId;
  final JobModel? initialJob;

  const WorkerJobDetailScreen({super.key, required this.jobId, this.initialJob});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(stringsProvider);
    final jobAsync = ref.watch(jobDetailProvider(jobId));
    // Fetch application status in parallel instead of waiting for jobDetailProvider.
    ref.watch(appliedProvider(jobId));
    final displayJob = jobAsync.asData?.value ?? initialJob;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: context.canPop()
            ? AppCircleIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: strings.back,
                onPressed: () => context.pop(),
              )
            : null,
        title: Text(strings.jobDetailsTitle, style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          const LanguageSelectorButton(),
          AppCircleIconButton(
            icon: Icons.refresh_rounded,
            tooltip: strings.refresh,
            onPressed: () {
              ref.invalidate(jobDetailProvider(jobId));
              ref.invalidate(appliedProvider(jobId));
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(top: BorderSide(color: AppColors.border)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings.perShiftLabel, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                    Text(
                      displayJob != null
                          ? '₹${displayJob.wageAmount.toStringAsFixed(0)}'
                          : (jobAsync.hasError ? '-' : '...'),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.success),
                    ),
                  ],
                ),
              ),
              AppSpacing.hMd,
              Expanded(
                flex: 2,
                child: displayJob != null
                    ? _ApplyButton(key: ValueKey(displayJob.id), job: displayJob, strings: strings)
                    : const SizedBox(height: AppDimensions.buttonHeight),
              ),
            ],
          ),
        ),
      ),
      body: AppAuraBackdrop(
        child: displayJob != null
            ? _buildJobBody(context, displayJob, strings)
            : (jobAsync.hasError
                ? Center(child: Text(strings.operationFailed))
                : Center(child: AppLoader(message: strings.loading))),
      ),
    );
  }

  Widget _buildJobBody(BuildContext context, JobModel job, AppStrings strings) {
    final isHindi = strings.language == AppLanguage.hindi;

    return SingleChildScrollView(
      padding: AppSpacing.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Job Availability Status Banner
          _buildAvailabilityStatusCard(job, strings),
          AppSpacing.vMd,

          // Business Identity Card (Verified Organizer)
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
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.business_rounded, color: Colors.white, size: 24),
                ),
                AppSpacing.hMd,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.businessName ?? (isHindi ? 'सत्यापित व्यवसाय' : 'Verified Business'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                      ),
                      AppSpacing.vXs,
                      Text(
                        '${job.businessLocality ?? job.locality}, ${job.city} • ${isHindi ? 'सत्यापित आयोजक' : 'Verified Host'}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.vMd,

          // Main Overview Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint,
                        borderRadius: AppDimensions.roundedPill,
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
                      ),
                      child: Text(
                        job.categoryName,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                      ),
                    ),
                    job.isExpired
                        ? AppBadge.neutral(label: job.availabilityStatusLabelFor(strings.language))
                        : AppBadge.success(label: job.availabilityStatusLabelFor(strings.language)),
                  ],
                ),
                AppSpacing.vXs,
                Text(
                  job.title,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                ),
                if (job.description != null && job.description!.isNotEmpty) ...[
                  AppSpacing.vSm,
                  Text(
                    job.description!,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                  ),
                ],
                const Divider(height: 24),

                // Shift & Timing
                _buildRow(
                  icon: Icons.calendar_today_rounded,
                  label: isHindi ? 'तारीख व शिफ्ट' : 'Date & Shift',
                  value: '${job.shiftDate} • ${job.formattedShiftTimeFor(strings.language)}',
                ),
                AppSpacing.vSm,

                // Quota
                _buildRow(
                  icon: Icons.people_outline_rounded,
                  label: isHindi ? 'आवश्यक कार्यकर्ता' : 'Workers Needed',
                  value: strings.workersNeeded(job.workersNeeded),
                ),
                AppSpacing.vSm,

                // Payment
                _buildRow(
                  icon: Icons.currency_rupee_rounded,
                  label: strings.perShiftLabel,
                  value: '₹${job.wageAmount.toStringAsFixed(0)} ${isHindi ? '/ प्रति शिफ्ट' : '/ Shift'}',
                  valueColor: AppColors.success,
                  isBold: true,
                ),
                if (job.paymentInstructions != null && job.paymentInstructions!.isNotEmpty) ...[
                  AppSpacing.vXs,
                  Padding(
                    padding: const EdgeInsets.only(left: 24),
                    child: Text(
                      '${isHindi ? 'भुगतान नियम:' : 'Payment note:'} ${job.paymentInstructions}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ),
                ],
                AppSpacing.vSm,

                // Reporting Venue & Address
                _buildRow(
                  icon: Icons.location_on_outlined,
                  label: isHindi ? 'रिपोर्टिंग स्थल व पता' : 'Reporting Venue & Address',
                  value: '${job.venueName != null && job.venueName!.isNotEmpty ? '${job.venueName}, ' : ''}${job.reportingAddress}, ${job.locality}, ${job.city} (${job.pincode})',
                ),
              ],
            ),
          ),
          AppSpacing.vMd,

          // Required Skills
          if (job.skills.isNotEmpty) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.skillsSection,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  AppSpacing.vSm,
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: job.skills.map((s) {
                      return Chip(
                        label: Text(
                          s.name,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                        ),
                        backgroundColor: AppColors.primaryTint,
                        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.22)),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            AppSpacing.vMd,
          ],

          // Perks & Requirements
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isHindi ? 'सुविधाएं व निर्देश' : 'Perks & Instructions',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                AppSpacing.vSm,
                _buildRow(
                  icon: Icons.restaurant_rounded,
                  label: isHindi ? 'भोजन सुविधा' : 'Food Provided',
                  value: job.foodProvided
                      ? (isHindi
                          ? 'हाँ ${job.foodDetails != null && job.foodDetails!.isNotEmpty ? '(${job.foodDetails})' : ''}'
                          : 'Yes ${job.foodDetails != null && job.foodDetails!.isNotEmpty ? '(${job.foodDetails})' : ''}')
                      : (isHindi ? 'नहीं' : 'No'),
                ),
                AppSpacing.vSm,
                _buildRow(
                  icon: Icons.directions_bus_outlined,
                  label: isHindi ? 'वाहन सुविधा' : 'Transport Provided',
                  value: job.transportProvided
                      ? (isHindi
                          ? 'हाँ ${job.transportDetails != null && job.transportDetails!.isNotEmpty ? '(${job.transportDetails})' : ''}'
                          : 'Yes ${job.transportDetails != null && job.transportDetails!.isNotEmpty ? '(${job.transportDetails})' : ''}')
                      : (isHindi ? 'नहीं' : 'No'),
                ),
                if (job.specialInstructions != null && job.specialInstructions!.isNotEmpty) ...[
                  AppSpacing.vSm,
                  _buildRow(
                    icon: Icons.info_outline_rounded,
                    label: isHindi ? 'विशेष निर्देश / ड्रेस कोड' : 'Special Instructions / Dress Code',
                    value: job.specialInstructions!,
                  ),
                ],
              ],
            ),
          ),
          AppSpacing.vXl,
        ],
      ),
    );
  }

  Widget _buildAvailabilityStatusCard(JobModel job, AppStrings strings) {
    final isHindi = strings.language == AppLanguage.hindi;

    if (job.isExpired) {
      return AppCard(
        borderColor: AppColors.border,
        backgroundColor: AppColors.surfaceMuted,
        child: Row(
          children: [
            const Icon(Icons.history_toggle_off_rounded, color: AppColors.textMuted, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.shiftExpired,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isHindi
                        ? 'इस कार्य की निर्धारित तिथि बीत चुकी है। अब नए आवेदन स्वीकार नहीं किए जा रहे हैं।'
                        : 'The date for this shift has passed. New applications are closed.',
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      borderColor: AppColors.primary.withValues(alpha: 0.35),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.primaryTint,
          AppColors.limeGlow.withValues(alpha: 0.45),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isHindi ? 'सक्रिय व उपलब्ध शिफ्ट' : 'Active & Available Shift',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                ),
                const SizedBox(height: 2),
                Text(
                  isHindi
                      ? 'यह शिफ्ट खुली है। कार्यकर्ता सीधे आवेदन कर सकते हैं।'
                      : 'This shift is open for application.',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
    bool isBold = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.primaryTint,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: AppColors.primaryMid),
        ),
        AppSpacing.hSm,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
                  color: valueColor ?? AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ApplyButton extends ConsumerStatefulWidget {
  const _ApplyButton({super.key, required this.job, required this.strings});
  final JobModel job;
  final AppStrings strings;

  @override
  ConsumerState<_ApplyButton> createState() => _ApplyButtonState();
}

class _ApplyButtonState extends ConsumerState<_ApplyButton> {
  bool _sending = false;

  Future<void> _apply() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await ref.read(jobRepositoryProvider).applyForJob(widget.job.id);
      if (mounted) ref.invalidate(appliedProvider(widget.job.id));
    } catch (error) {
      if (!mounted) return;
      final message = error is PostgrestException && error.code == 'P0001'
          ? error.message : widget.strings.operationFailed;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final strings = widget.strings;
    final hindi = strings.language == AppLanguage.hindi;
    final provider = appliedProvider(job.id);
    return ref.watch(provider).when(
      loading: () => const SizedBox(
        height: AppDimensions.buttonHeight,
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              color: AppColors.primary,
              strokeWidth: 2.5,
            ),
          ),
        ),
      ),
      error: (_, _) => AppSecondaryButton(
        label: hindi ? 'फिर कोशिश करें' : 'Retry status',
        onPressed: () => ref.invalidate(provider),
      ),
      data: (applied) {
        final open = job.isAvailableForShift && job.spotsRemaining > 0;
        if (applied || !open) {
          return AppSecondaryButton(
            label: applied ? (hindi ? 'आवेदन भेज दिया' : 'Applied')
                : (hindi ? 'आवेदन बंद हैं' : 'Applications closed'),
            onPressed: null,
          );
        }
        return AppPrimaryButton(
          label: strings.applyNow, icon: Icons.send_rounded,
          isLoading: _sending, onPressed: _apply,
        );
      },
    );
  }
}
