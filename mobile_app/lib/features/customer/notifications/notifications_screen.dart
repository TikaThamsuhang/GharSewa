import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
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
            return const AsyncStateView(
              icon: Icons.notifications_none_rounded,
              title: 'No notifications yet',
              message: 'Updates on your bookings, quotations, and complaints will appear here.',
            );
          }

          return RefreshIndicator(
            onRefresh: () => ref.refresh(notificationsListProvider.future),
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final n = items[index];
                return Card(
                  color: n.isRead ? AppColors.surface : AppColors.primarySoft,
                  child: ListTile(
                    leading: Icon(
                      n.isRead ? Icons.notifications_outlined : Icons.notifications_active_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(n.title, style: Theme.of(context).textTheme.titleMedium),
                    subtitle: Text(n.body),
                    onTap: () async {
                      if (!n.isRead) {
                        await ref.read(customerRepositoryProvider).markNotificationRead(n.id);
                        ref.invalidate(notificationsListProvider);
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
