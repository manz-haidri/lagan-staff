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
import '../../../../core/widgets/worker_avatar.dart';
import '../../../owner/presentation/owner_onboarding_notifier.dart';
import '../../data/job_repository.dart';
import '../../models/job_model.dart';
import '../../models/job_status.dart';
import '../../presentation/job_form_notifier.dart';
import '../../presentation/owner_jobs_notifier.dart';

class OwnerJobDetailScreen extends ConsumerStatefulWidget {
  final String jobId;
  final JobModel? initialJob;

  const OwnerJobDetailScreen({super.key, required this.jobId, this.initialJob});

  @override
  ConsumerState<OwnerJobDetailScreen> createState() => _OwnerJobDetailScreenState();
}

class _OwnerJobDetailScreenState extends ConsumerState<OwnerJobDetailScreen> {
  String? _confirming;

  Future<void> _confirm(JobApplicant applicant, AppStrings strings) async {
    if (_confirming != null) return;
    setState(() => _confirming = applicant.id);
    try {
      await ref.read(jobRepositoryProvider).confirmApplicant(widget.jobId, applicant.id);
      if (!mounted) return;
      ref.invalidate(applicantsProvider(widget.jobId));
      ref.invalidate(jobDetailProvider(widget.jobId));
      ref.invalidate(ownerJobsListProvider);
      ref.invalidate(ownerJobHistoryProvider);
      ref.invalidate(ownerBusinessStatsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            strings.language == AppLanguage.hindi
                ? '${applicant.name} की बुकिंग पक्की हो गई!'
                : '${applicant.name} confirmed for this shift!',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.operationFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _confirming = null);
    }
  }

  bool _isCancelling = false;
  bool _isUpdating = false;

  void _showCancelDialog(BuildContext context, JobModel job, AppStrings strings) {
    final reasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(strings.cancelJobTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.cancelJobConfirmationDesc,
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            AppSpacing.vMd,
            TextField(
              controller: reasonController,
              decoration: InputDecoration(
                labelText: strings.cancelReasonLabel,
                hintText: strings.cancelReasonHint,
                border: const OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(strings.noWord),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              setState(() => _isCancelling = true);
              try {
                await ref.read(jobRepositoryProvider).cancelJob(
                  job.id,
                  reason: reasonController.text.trim().isEmpty ? null : reasonController.text.trim(),
                );
                ref.invalidate(jobDetailProvider(job.id));
                ref.invalidate(ownerJobsListProvider);
                ref.invalidate(ownerJobHistoryProvider);
                ref.invalidate(ownerBusinessStatsProvider);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(strings.jobCancelledSuccess),
                      backgroundColor: AppColors.success,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(strings.operationFailed), backgroundColor: AppColors.error),
                  );
                }
              } finally {
                if (mounted) setState(() => _isCancelling = false);
              }
            },
            child: Text(strings.yesCancelButton, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showUpdatePublishedDialog(BuildContext context, JobModel job, AppStrings strings) {
    final venueController = TextEditingController(text: job.venueName ?? '');
    final addressController = TextEditingController(text: job.reportingAddress);
    final localityController = TextEditingController(text: job.locality);
    final descController = TextEditingController(text: job.description ?? '');
    final instructionsController = TextEditingController(text: job.specialInstructions ?? '');
    final paymentController = TextEditingController(text: job.paymentInstructions ?? '');
    bool food = job.foodProvided;
    final foodDetailsController = TextEditingController(text: job.foodDetails ?? '');
    bool transport = job.transportProvided;
    final transportDetailsController = TextEditingController(text: job.transportDetails ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        strings.updateJobDetailsTitle,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(sheetCtx),
                    ),
                  ],
                ),
                Text(
                  strings.updateJobDetailsDesc,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const Divider(height: 24),

                TextField(
                  controller: venueController,
                  decoration: InputDecoration(
                    labelText: strings.venueNameLabel,
                    border: const OutlineInputBorder(),
                  ),
                ),
                AppSpacing.vSm,

                TextField(
                  controller: addressController,
                  decoration: InputDecoration(
                    labelText: strings.reportingAddressLabel,
                    border: const OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                AppSpacing.vSm,

                TextField(
                  controller: localityController,
                  decoration: InputDecoration(
                    labelText: strings.localityLabel,
                    border: const OutlineInputBorder(),
                  ),
                ),
                AppSpacing.vSm,

                TextField(
                  controller: descController,
                  decoration: InputDecoration(
                    labelText: strings.descriptionLabel,
                    border: const OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                AppSpacing.vSm,

                TextField(
                  controller: instructionsController,
                  decoration: InputDecoration(
                    labelText: strings.specialInstructionsFieldLabel,
                    border: const OutlineInputBorder(),
                  ),
                ),
                AppSpacing.vSm,

                TextField(
                  controller: paymentController,
                  decoration: InputDecoration(
                    labelText: strings.paymentInstructionsFieldLabel,
                    border: const OutlineInputBorder(),
                  ),
                ),
                AppSpacing.vSm,

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(strings.foodSummaryLabel, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  value: food,
                  activeThumbColor: AppColors.primary,
                  onChanged: (v) => setSheetState(() => food = v),
                ),
                if (food) ...[
                  TextField(
                    controller: foodDetailsController,
                    decoration: InputDecoration(
                      labelText: strings.foodDetailsFieldLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  AppSpacing.vSm,
                ],

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(strings.transportSummaryLabel, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  value: transport,
                  activeThumbColor: AppColors.primary,
                  onChanged: (v) => setSheetState(() => transport = v),
                ),
                if (transport) ...[
                  TextField(
                    controller: transportDetailsController,
                    decoration: InputDecoration(
                      labelText: strings.transportDetailsFieldLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  AppSpacing.vSm,
                ],

                AppSpacing.vMd,
                AppPrimaryButton(
                  label: _isUpdating ? strings.updatingButton : strings.saveUpdatesButton,
                  icon: Icons.check_circle_rounded,
                  onPressed: _isUpdating
                      ? null
                      : () async {
                          if (addressController.text.trim().isEmpty || localityController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(strings.addressAndLocalityRequired), backgroundColor: AppColors.error),
                            );
                            return;
                          }

                          Navigator.pop(sheetCtx);
                          setState(() => _isUpdating = true);

                          try {
                            await ref.read(jobRepositoryProvider).updatePublishedJob(
                              jobId: job.id,
                              venueName: venueController.text.trim().isEmpty ? null : venueController.text.trim(),
                              reportingAddress: addressController.text.trim(),
                              locality: localityController.text.trim(),
                              description: descController.text.trim().isEmpty ? null : descController.text.trim(),
                              specialInstructions: instructionsController.text.trim().isEmpty ? null : instructionsController.text.trim(),
                              paymentInstructions: paymentController.text.trim().isEmpty ? null : paymentController.text.trim(),
                              foodProvided: food,
                              foodDetails: food && foodDetailsController.text.trim().isNotEmpty ? foodDetailsController.text.trim() : null,
                              transportProvided: transport,
                              transportDetails: transport && transportDetailsController.text.trim().isNotEmpty ? transportDetailsController.text.trim() : null,
                            );

                            ref.invalidate(jobDetailProvider(job.id));
                            ref.invalidate(ownerJobsListProvider);
                            ref.invalidate(ownerJobHistoryProvider);
                            ref.invalidate(ownerBusinessStatsProvider);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(strings.jobDetailsUpdatedSuccess),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('${strings.updateFailedPrefix}$e'), backgroundColor: AppColors.error),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _isUpdating = false);
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final jobAsync = ref.watch(jobDetailProvider(widget.jobId));
    ref.watch(applicantsProvider(widget.jobId));
    final displayJob = jobAsync.asData?.value ?? widget.initialJob;
    final strings = ref.watch(stringsProvider);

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
              ref.invalidate(jobDetailProvider(widget.jobId));
              ref.invalidate(applicantsProvider(widget.jobId));
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: AppAuraBackdrop(
        child: displayJob != null
            ? _buildBody(context, displayJob, strings)
            : (jobAsync.hasError
                ? const Center(child: Text('Could not load the data. Please try again.'))
                : Center(child: AppLoader(message: strings.loading))),
      ),
    );
  }

  Widget _buildBody(BuildContext context, JobModel job, AppStrings strings) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(jobDetailProvider(widget.jobId));
        ref.invalidate(applicantsProvider(widget.jobId));
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Notification Banner
            _buildStatusBanner(context, job, strings),
            AppSpacing.vMd,

            _buildApplicantsSection(context, job, strings),
            AppSpacing.vMd,
          // Main Job Overview Card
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
                        strings.localizeBilingual(job.categoryName),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                      ),
                    ),
                    _buildStatusBadge(job, strings),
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
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.3),
                  ),
                ],
                const Divider(height: 24),

                // Shift & Timing
                _buildInfoRow(
                  icon: Icons.calendar_today_rounded,
                  label: strings.dateAndShiftLabel,
                  value: '${job.shiftDate} • ${job.formattedShiftTimeFor(strings.language)}',
                ),
                AppSpacing.vSm,

                // Workers Quota
                _buildInfoRow(
                  icon: Icons.people_outline_rounded,
                  label: strings.workersNeededSummaryLabel,
                  value: strings.workersNeededWithConfirmed(job.workersNeeded, job.workersConfirmed),
                ),
                AppSpacing.vSm,

                // Wage
                _buildInfoRow(
                  icon: Icons.currency_rupee_rounded,
                  label: strings.wageSummaryLabel,
                  value: job.formattedWageFor(strings.language),
                  valueColor: AppColors.success,
                  isBold: true,
                ),
                if (job.paymentInstructions != null && job.paymentInstructions!.isNotEmpty) ...[
                  AppSpacing.vXs,
                  Padding(
                    padding: const EdgeInsets.only(left: 24),
                    child: Text(
                      '${strings.paymentInstructionsPrefix}${job.paymentInstructions}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ),
                ],
                AppSpacing.vSm,

                // Venue & Location
                _buildInfoRow(
                  icon: Icons.location_on_outlined,
                  label: strings.venueAddressSummaryLabel,
                  value: '${job.venueName != null && job.venueName!.isNotEmpty ? '${job.venueName}, ' : ''}${job.reportingAddress}, ${job.locality}, ${job.city} (${job.pincode})',
                ),
              ],
            ),
          ),
          AppSpacing.vMd,

          // Required Skills Card
          if (job.skills.isNotEmpty) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.skillsSection, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  AppSpacing.vSm,
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: job.skills.map((s) {
                      return Chip(
                        label: Text(
                          strings.localizeBilingual(s.name),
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

          // Perks & Requirements Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strings.perksAndRequirementsTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                AppSpacing.vSm,
                _buildInfoRow(
                  icon: Icons.restaurant_rounded,
                  label: strings.foodSummaryLabel,
                  value: job.foodProvided
                      ? (job.foodDetails != null && job.foodDetails!.trim().isNotEmpty
                          ? '${strings.yesWord} (${strings.localizeBilingual(job.foodDetails!)})'
                          : strings.yesWord)
                      : strings.noWord,
                ),
                AppSpacing.vSm,
                _buildInfoRow(
                  icon: Icons.directions_bus_outlined,
                  label: strings.transportSummaryLabel,
                  value: job.transportProvided
                      ? (job.transportDetails != null && job.transportDetails!.trim().isNotEmpty
                          ? '${strings.yesWord} (${strings.localizeBilingual(job.transportDetails!)})'
                          : strings.yesWord)
                      : strings.noWord,
                ),
                if (job.specialInstructions != null && job.specialInstructions!.isNotEmpty) ...[
                  AppSpacing.vSm,
                  _buildInfoRow(
                    icon: Icons.info_outline_rounded,
                    label: strings.specialInstructionsSummaryLabel,
                    value: strings.localizeBilingual(job.specialInstructions!),
                  ),
                ],
              ],
            ),
          ),
          AppSpacing.vLg,

          // Action Buttons:
          // 0. Attendance Roster (Phase 7)
          if (job.status == JobStatus.published) ...[
            AppPrimaryButton(
              label: strings.viewAttendanceRosterButton,
              icon: Icons.how_to_reg_rounded,
              onPressed: () => context.push('/owner/attendance/${job.id}'),
            ),
            AppSpacing.vSm,
          ],

          // 1. For Published Jobs: Update Non-Critical Details
          if (job.status == JobStatus.published && !job.isExpired) ...[
            AppSecondaryButton(
              label: strings.updateJobDetailsButton,
              icon: Icons.edit_note_rounded,
              onPressed: () => _showUpdatePublishedDialog(context, job, strings),
            ),
            AppSpacing.vSm,
          ],

          // 2. For Draft/Rejected: Full Wizard Edit
          if (job.status.isEditable) ...[
            AppSecondaryButton(
              label: strings.editJobTitle,
              icon: Icons.edit_note_rounded,
              onPressed: () {
                ref.read(jobFormNotifierProvider.notifier).loadExistingJob(job);
                context.push('/jobs/create');
              },
            ),
            AppSpacing.vSm,
          ],

          // 3. Cancel Job
          if (job.status.isCancellable) ...[
            AppSecondaryButton(
              label: _isCancelling ? strings.cancellingButton : strings.cancelJobButton,
              icon: Icons.cancel_outlined,
              borderColor: AppColors.error,
              onPressed: _isCancelling ? null : () => _showCancelDialog(context, job, strings),
            ),
            AppSpacing.vSm,
          ],
        ],
      ),
    ),
    );
  }

  Widget _buildApplicantsSection(BuildContext context, JobModel job, AppStrings strings) {
    final isHindi = strings.language == AppLanguage.hindi;
    final applicantsAsync = ref.watch(applicantsProvider(job.id));

    return AppCard(
      borderColor: AppColors.primary.withValues(alpha: 0.25),
      child: applicantsAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: LinearProgressIndicator(color: AppColors.primary),
        ),
        error: (_, _) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                isHindi ? 'इच्छुक कार्यकर्ता लोड नहीं हो सके।' : 'Could not load interested workers.',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(applicantsProvider(job.id)),
              child: Text(isHindi ? 'फिर लोड करें' : 'Retry'),
            ),
          ],
        ),
        data: (applicants) {
          final pendingCount = applicants.where((a) => a.bookingStatus == null).length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.people_alt_rounded, size: 18, color: AppColors.primaryDark),
                      const SizedBox(width: 8),
                      Text(
                        isHindi
                            ? 'इच्छुक कार्यकर्ता (${applicants.length})'
                            : 'Interested Workers (${applicants.length})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  if (pendingCount > 0)
                    AppBadge.pending(
                      label: isHindi ? '$pendingCount प्रतीक्षित' : '$pendingCount Pending',
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isHindi
                    ? 'जिन कार्यकर्ताओं ने इस शिफ्ट के लिए आवेदन किया है, उन्हें यहाँ से पक्का करें।'
                    : 'Workers who applied for this shift. Confirm to hire them.',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              if (applicants.isEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: AppDimensions.roundedMedium,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    isHindi
                        ? 'अभी तक किसी कार्यकर्ता ने आवेदन नहीं किया है।'
                        : 'No workers have applied for this job yet.',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
              ] else ...[
                const Divider(height: 20),
                ...applicants.map((applicant) {
                  final isPending = applicant.bookingStatus == null;
                  final isConfirmingThis = _confirming == applicant.id;
                  final canConfirm = isPending &&
                      _confirming == null &&
                      job.isAvailableForShift &&
                      job.spotsRemaining > 0;
                  final metaParts = [
                    if (applicant.locality != null && applicant.locality!.isNotEmpty) applicant.locality!,
                    if (applicant.phone != null && applicant.phone!.isNotEmpty) applicant.phone!,
                  ];

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        const WorkerAvatarCircle(radius: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                applicant.name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (metaParts.isNotEmpty)
                                Text(
                                  metaParts.join(' • '),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                )
                              else if (isPending)
                                Text(
                                  isHindi ? 'इच्छुक • बुकिंग प्रतीक्षित' : 'Interested • Applied',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.warningDark,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (isPending)
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              minimumSize: const Size(0, 34),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppDimensions.roundedPill,
                              ),
                            ),
                            onPressed: canConfirm ? () => _confirm(applicant, strings) : null,
                            child: isConfirmingThis
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : Text(
                                    isHindi ? 'पक्का करें' : 'Confirm',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                  ),
                          )
                        else
                          AppBadge.success(
                            label: applicant.bookingStatus!.replaceAll('_', ' '),
                          ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatusBanner(BuildContext context, JobModel job, AppStrings strings) {
    if (job.status == JobStatus.pendingAdminApproval) {
      return AppCard(
        borderColor: AppColors.warningBorder,
        backgroundColor: AppColors.warningBg,
        child: Row(
          children: [
            const Icon(Icons.hourglass_top_rounded, color: AppColors.warning, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.firstJobUnderReviewTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.warningDark)),
                  const SizedBox(height: 2),
                  Text(strings.firstJobUnderReviewDesc, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (job.status == JobStatus.rejected) {
      return AppCard(
        borderColor: AppColors.error.withValues(alpha: 0.45),
        backgroundColor: AppColors.error.withValues(alpha: 0.08),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.jobRejectedTitle(job.adminRejectionReason ?? strings.notEntered),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.error),
                  ),
                ),
              ],
            ),
            AppSpacing.vSm,
            AppPrimaryButton(
              label: strings.editJobTitle,
              icon: Icons.edit_note_rounded,
              onPressed: () {
                ref.read(jobFormNotifierProvider.notifier).loadExistingJob(job);
                context.push('/jobs/create');
              },
            ),
          ],
        ),
      );
    }

    if (job.status == JobStatus.published) {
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
                    Text(strings.shiftExpiredTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                    const SizedBox(height: 2),
                    Text(strings.shiftExpiredDesc, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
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
            const Icon(Icons.check_circle_outline_rounded, color: AppColors.success, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.jobIsLiveTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
                  const SizedBox(height: 2),
                  Text(strings.jobIsLiveDesc, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (job.status == JobStatus.cancelled) {
      return AppCard(
        borderColor: AppColors.border,
        backgroundColor: AppColors.surfaceMuted,
        child: Row(
          children: [
            const Icon(Icons.block_rounded, color: AppColors.textMuted, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.jobCancelledTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                  if (job.cancellationReason != null)
                    Text('${strings.cancellationReasonPrefix}${job.cancellationReason}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildInfoRow({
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
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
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

  Widget _buildStatusBadge(JobModel job, AppStrings strings) {
    if (job.status == JobStatus.published && job.isExpired) {
      return AppBadge.neutral(label: strings.expiredStatus);
    }
    final label = job.status.displayNameFor(strings.language);
    switch (job.status) {
      case JobStatus.published:
        return AppBadge.success(label: label);
      case JobStatus.pendingAdminApproval:
        return AppBadge.pending(label: label);
      case JobStatus.draft:
        return AppBadge.neutral(label: label);
      case JobStatus.rejected:
        return AppBadge.error(label: label);
      case JobStatus.cancelled:
        return AppBadge.neutral(label: label);
      case JobStatus.filled:
        return AppBadge.success(label: label);
      case JobStatus.inProgress:
        return AppBadge.pending(label: label);
      case JobStatus.completed:
        return AppBadge.neutral(label: label);
    }
  }
}
