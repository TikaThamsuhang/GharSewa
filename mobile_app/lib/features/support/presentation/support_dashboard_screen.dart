import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/notification_bell_bar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/urgency_badge.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../customer/models/customer_models.dart';
import '../data/support_admin_repository.dart';

final supportDashboardProvider =
    FutureProvider.autoDispose<SupportDashboardCounts>((ref) {
  return ref.watch(supportAdminRepositoryProvider).fetchSupportDashboard();
});

final supportBookingsProvider =
    FutureProvider.autoDispose<List<BookingModel>>((ref) {
  return ref.watch(supportAdminRepositoryProvider).fetchAllBookings();
});

final supportComplaintsProvider =
    FutureProvider.autoDispose<List<ComplaintItemModel>>((ref) {
  return ref.watch(supportAdminRepositoryProvider).fetchComplaints();
});

class SupportDashboardScreen extends ConsumerStatefulWidget {
  const SupportDashboardScreen({super.key});

  @override
  ConsumerState<SupportDashboardScreen> createState() =>
      _SupportDashboardScreenState();
}

class _SupportDashboardScreenState extends ConsumerState<SupportDashboardScreen> {
  int _tabIndex = 0;
  String _statusFilter = 'ALL';

  Future<void> _refreshAll() async {
    ref.invalidate(supportDashboardProvider);
    ref.invalidate(supportBookingsProvider);
    ref.invalidate(supportComplaintsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.lg,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('GHARSEWA Support'),
            if (user != null)
              Text(
                user.fullName,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          NotificationBellWithPopup(
            isGuest: false,
            isTechnician: false,
            onTap: () => context.push('/customer/notifications'),
          ),
          IconButton(
            tooltip: 'Create Phone / WhatsApp Booking',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () async {
              await context.push('/support/create-booking');
              _refreshAll();
            },
          ),
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
      ),
      body: _tabIndex == 0
          ? _QueueTab(
              statusFilter: _statusFilter,
              onFilterChanged: (v) => setState(() => _statusFilter = v),
              onRefresh: _refreshAll,
            )
          : _ComplaintsTab(onRefresh: _refreshAll),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) {
          setState(() => _tabIndex = idx);
          _refreshAll();
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.support_agent_outlined),
            selectedIcon: Icon(Icons.support_agent_rounded),
            label: 'Queue',
          ),
          NavigationDestination(
            icon: Icon(Icons.report_problem_outlined),
            selectedIcon: Icon(Icons.report_problem_rounded),
            label: 'Complaints',
          ),
        ],
      ),
    );
  }
}

class _QueueTab extends ConsumerWidget {
  const _QueueTab({
    required this.statusFilter,
    required this.onFilterChanged,
    required this.onRefresh,
  });

  final String statusFilter;
  final ValueChanged<String> onFilterChanged;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final countsAsync = ref.watch(supportDashboardProvider);
    final bookingsAsync = ref.watch(supportBookingsProvider);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          countsAsync.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const SizedBox.shrink(),
            data: (c) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _KpiChip('New', c.requested, AppColors.warningSoft, AppColors.warning),
                _KpiChip('Assigned', c.technicianAssigned, AppColors.infoSoft, AppColors.info),
                _KpiChip('Estimates', c.estimateReceived + c.awaitingCustomerApproval,
                    AppColors.accentSoft, AppColors.accent),
                _KpiChip('Review/Pay', c.workSubmitted + c.awaitingPayment,
                    AppColors.primarySoft, AppColors.primary),
                _KpiChip('On Hold', c.onHold + c.disputed, AppColors.errorSoft, AppColors.error),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final entry in const [
                  ('ALL', 'All'),
                  ('REQUESTED', 'Requested'),
                  ('ASSIGNMENT', 'Assignment'),
                  ('ESTIMATE', 'Estimates'),
                  ('PROGRESS', 'In Progress'),
                  ('PAYMENT', 'Review / Pay'),
                  ('HOLD', 'On Hold / Disputed'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.$2),
                      selected: statusFilter == entry.$1,
                      onSelected: (_) => onFilterChanged(entry.$1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          bookingsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: GharSewaLoadingView(),
            ),
            error: (err, _) => AsyncStateView(
              icon: Icons.wifi_off_rounded,
              isError: true,
              title: 'Could not load bookings',
              message: err.toString(),
              onRetry: onRefresh,
            ),
            data: (bookings) {
              final filtered = bookings.where((b) {
                return switch (statusFilter) {
                  'REQUESTED' => b.status == 'REQUESTED',
                  'ASSIGNMENT' => b.status == 'TECHNICIAN_ASSIGNED' ||
                      b.status == 'TECHNICIAN_DECLINED' ||
                      b.status == 'TECHNICIAN_ACCEPTED',
                  'ESTIMATE' => b.status == 'ESTIMATE_RECEIVED' ||
                      b.status == 'AWAITING_CUSTOMER_APPROVAL' ||
                      b.status == 'QUOTATION_SENT' ||
                      b.status == 'QUOTATION_REJECTED',
                  'PROGRESS' => b.status == 'CONFIRMED' ||
                      b.status == 'IN_PROGRESS' ||
                      b.status == 'INSPECTION_SCHEDULED' ||
                      b.status == 'INSPECTION_COMPLETED',
                  'PAYMENT' => b.status == 'WORK_SUBMITTED' ||
                      b.status == 'WORK_REJECTED' ||
                      b.status == 'AWAITING_PAYMENT',
                  'HOLD' => b.status == 'ON_HOLD' || b.status == 'DISPUTED',
                  _ => true,
                };
              }).toList();

              if (filtered.isEmpty) {
                return const AsyncStateView(
                  icon: Icons.inbox_outlined,
                  title: 'No matching bookings',
                  message: 'Create a Phone/WhatsApp request or switch filter.',
                );
              }

              return Column(
                children: filtered
                    .map(
                      (b) => Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: Material(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () async {
                              await context.push('/support/bookings/${b.id}');
                              onRefresh();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.borderSoft),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${b.serviceName} · ${b.sourceChannel}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontFamily: AppFontFamily.display,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.hearth,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      AppStatusBadge(status: b.status),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Customer: ${b.customerName} (${b.customerPhone})',
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    'Technician: ${b.technicianName.isNotEmpty ? b.technicianName : "Unassigned"}',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                  if (b.problemName.isNotEmpty)
                                    Text(
                                      'Problem: ${b.problemName}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      UrgencyBadge(urgency: b.urgency, compact: true),
                                      const Spacer(),
                                      const Text(
                                        'Coordinate →',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _KpiChip extends StatelessWidget {
  const _KpiChip(this.label, this.count, this.bg, this.fg);
  final String label;
  final int count;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(
        '$label: $count',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class _ComplaintsTab extends ConsumerWidget {
  const _ComplaintsTab({required this.onRefresh});
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final complaintsAsync = ref.watch(supportComplaintsProvider);
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: complaintsAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => AsyncStateView(
          icon: Icons.wifi_off_rounded,
          isError: true,
          title: 'Failed to load complaints',
          message: err.toString(),
          onRetry: onRefresh,
        ),
        data: (list) {
          if (list.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 60),
                AsyncStateView(
                  icon: Icons.check_circle_outline,
                  title: 'No complaints',
                  message: 'Customer complaints will appear here for coordination.',
                ),
              ],
            );
          }
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (_, idx) {
              final c = list[idx];
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderSoft),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            c.subject,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        AppStatusBadge(status: c.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('By: ${c.submittedByName}',
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 6),
                    Text(c.description),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
