import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/widgets/app_atmosphere.dart';
import '../../../core/widgets/app_cards.dart';
import '../../../core/widgets/empty_state.dart';
import '../models/notification_item_model.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../notification_route.dart';
import '../presentation/notification_center_notifier.dart';

class NotificationCenterScreen extends ConsumerStatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  ConsumerState<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState
    extends ConsumerState<NotificationCenterScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        final unreadOnly = _tabController.index == 1;
        ref
            .read(notificationCenterProvider.notifier)
            .setUnreadFilter(unreadOnly);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(notificationCenterProvider.notifier).loadNotifications();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _formatRelativeTime(DateTime dateTime, AppStrings strings) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return strings.timeJustNow;
    } else if (difference.inMinutes < 60) {
      return strings.timeMinutesAgo(difference.inMinutes);
    } else if (difference.inHours < 24) {
      return strings.timeHoursAgo(difference.inHours);
    } else if (difference.inDays == 1) {
      return strings.timeYesterday;
    } else if (difference.inDays < 7) {
      return strings.timeDaysAgo(difference.inDays);
    } else {
      return DateFormat('dd MMM, hh:mm a').format(dateTime);
    }
  }

  IconData _getEventIcon(NotificationEventType type) {
    switch (type) {
      case NotificationEventType.newJob:
        return Icons.work_outline;
      case NotificationEventType.bookingConfirmed:
        return Icons.check_circle_outline;
      case NotificationEventType.shiftReminder:
        return Icons.alarm;
      case NotificationEventType.jobCancelled:
        return Icons.cancel_outlined;
      case NotificationEventType.applicationReceived:
        return Icons.assignment_ind_outlined;
      case NotificationEventType.applicationApproved:
        return Icons.verified_outlined;
      case NotificationEventType.applicationRejected:
        return Icons.block_outlined;
      case NotificationEventType.other:
        return Icons.notifications_none;
    }
  }

  Color _getIconColor(NotificationEventType type) {
    switch (type) {
      case NotificationEventType.newJob:
        return AppColors.accent;
      case NotificationEventType.bookingConfirmed:
      case NotificationEventType.applicationApproved:
        return AppColors.success;
      case NotificationEventType.shiftReminder:
        return AppColors.warning;
      case NotificationEventType.jobCancelled:
      case NotificationEventType.applicationRejected:
        return AppColors.error;
      case NotificationEventType.applicationReceived:
        return AppColors.primary;
      case NotificationEventType.other:
        return AppColors.textSecondary;
    }
  }

  void _handleNotificationTap(NotificationItemModel item) {
    if (!item.isRead) {
      ref.read(notificationCenterProvider.notifier).markAsRead(item.id);
    }

    final route = notificationRoute(item.entityType, item.entityId,
        ref.read(authNotifierProvider).userProfile?.primaryRole,
        jobId: item.data['job_id']?.toString(), event: item.eventType.toDbString());
    if (route != '/notifications') context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(stringsProvider);
    final state = ref.watch(notificationCenterProvider);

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
        title: Text(
          strings.notificationCenterTitle,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        backgroundColor: AppColors.surface,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        actions: [
          const LanguageSelectorButton(),
          AppCircleIconButton(
            tooltip: strings.markAllAsReadTooltip,
            icon: Icons.done_all,
            iconColor: state.unreadCount > 0 ? AppColors.primary : AppColors.textMuted,
            onPressed: state.unreadCount > 0
                ? () {
                    ref
                        .read(notificationCenterProvider.notifier)
                        .markAllAsRead();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(strings.allMarkedAsReadMessage),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                : null,
          ),
          AppCircleIconButton(
            tooltip: strings.notificationSettingsTooltip,
            icon: Icons.settings_outlined,
            iconColor: AppColors.textSecondary,
            onPressed: () {
              context.push('/settings/notifications');
            },
          ),
          const SizedBox(width: 4),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primaryDark,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          tabs: [
            Tab(text: strings.tabAll),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(strings.tabUnread),
                  if (state.unreadCount > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: AppDimensions.roundedPill,
                      ),
                      child: Text(
                        '${state.unreadCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: AppAuraBackdrop(
        child: RefreshIndicator(
          onRefresh: () => ref
              .read(notificationCenterProvider.notifier)
              .loadNotifications(),
          color: AppColors.primary,
          child: state.isLoading && state.notifications.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : state.notifications.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                        EmptyStateWidget(
                          icon: Icons.notifications_off_outlined,
                          title: strings.noNotificationsTitle,
                          description: strings.noNotificationsDesc,
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: state.notifications.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = state.notifications[index];
                        final iconColor = _getIconColor(item.eventType);
                        return AppCard(
                          onTap: () => _handleNotificationTap(item),
                          backgroundColor: item.isRead
                              ? AppColors.surface
                              : AppColors.primaryTint.withValues(alpha: 0.5),
                          borderColor: item.isRead
                              ? AppColors.border
                              : AppColors.primary.withValues(alpha: 0.35),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: iconColor.withValues(alpha: 0.14),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: iconColor.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Icon(
                                  _getEventIcon(item.eventType),
                                  color: iconColor,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.title,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: item.isRead
                                                  ? FontWeight.w600
                                                  : FontWeight.w800,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: item.isRead
                                                ? AppColors.surfaceMuted
                                                : AppColors.surface,
                                            borderRadius: AppDimensions.roundedPill,
                                          ),
                                          child: Text(
                                            _formatRelativeTime(item.createdAt, strings),
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      item.body,
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.35,
                                        color: item.isRead
                                            ? AppColors.textSecondary
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (!item.isRead)
                                    Container(
                                      width: 9,
                                      height: 9,
                                      margin: const EdgeInsets.only(top: 4, bottom: 6),
                                      decoration: const BoxDecoration(
                                        color: AppColors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: AppColors.textMuted,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ),
    );
  }
}
