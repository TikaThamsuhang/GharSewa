import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/notification_bell_bar.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';

final notificationsListProvider = FutureProvider.autoDispose<List<NotificationModel>>((ref) {
  return ref.watch(customerRepositoryProvider).fetchNotifications();
});

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifsAsync = ref.watch(notificationsListProvider);
    final isTechnician =
        ref.watch(authControllerProvider).user?.role == 'TECHNICIAN';

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: const GharSewaCircleBackButton(),
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: () async {
              await ref.read(customerRepositoryProvider).markAllNotificationsRead();
              ref.invalidate(notificationsListProvider);
            },
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: notifsAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => AsyncStateView(
          icon: Icons.wifi_off_rounded,
          isError: true,
          title: 'Failed to load notifications',
          message: err.toString(),
          onRetry: () => ref.invalidate(notificationsListProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () => ref.refresh(notificationsListProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.xl),
                children: const [
                  SizedBox(height: 80),
                  AsyncStateView(
                    icon: Icons.notifications_none_rounded,
                    title: 'No notifications yet',
                    message: 'Updates on your bookings, quotations, and complaints will appear here.',
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => ref.refresh(notificationsListProvider.future),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final n = items[index];
                return Material(
                  color: n.isRead ? AppColors.surface : AppColors.primarySoft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: n.isRead
                          ? AppColors.borderSoft
                          : AppColors.primary.withValues(alpha: 0.28),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: CircleAvatar(
                      radius: 20,
                      backgroundColor: n.isRead ? AppColors.surfaceSoft : AppColors.surface,
                      child: Icon(
                        n.isRead
                            ? Icons.notifications_outlined
                            : Icons.notifications_active_rounded,
                        color: n.isRead ? AppColors.textSecondary : AppColors.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      n.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w700,
                          ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (n.body.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(n.body),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          formatNotificationRelativeTime(n.createdAt),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSubtle,
                          ),
                        ),
                      ],
                    ),
                    isThreeLine: n.body.isNotEmpty,
                    onTap: () async {
                      if (!n.isRead) {
                        await ref.read(customerRepositoryProvider).markNotificationRead(n.id);
                        ref.invalidate(notificationsListProvider);
                      }
                      if (context.mounted &&
                          n.referenceType == 'BOOKING' &&
                          n.referenceId != null &&
                          n.referenceId!.isNotEmpty) {
                        context.push(
                          isTechnician
                              ? '/technician/bookings/${n.referenceId}'
                              : '/customer/bookings/${n.referenceId}',
                        );
                      }
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
