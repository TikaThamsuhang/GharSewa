import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/urgency_badge.dart';
import '../../customer/models/customer_models.dart';
import '../data/technician_repository.dart';

final technicianBookingsProvider = FutureProvider.autoDispose<List<BookingModel>>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchBookings();
});

class TechnicianRequestsTab extends ConsumerStatefulWidget {
  const TechnicianRequestsTab({super.key});

  @override
  ConsumerState<TechnicianRequestsTab> createState() =>
      _TechnicianRequestsTabState();
}

class _TechnicianRequestsTabState extends ConsumerState<TechnicianRequestsTab> {
  String _filter = 'ALL';

  String _shortRef(String id) {
    final cleaned = id.replaceAll('-', '');
    if (cleaned.length <= 6) return '#${cleaned.toUpperCase()}';
    return '#${cleaned.substring(0, 6).toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final bookingsAsync = ref.watch(technicianBookingsProvider);

    return Column(
      children: [
        SizedBox(
          height: 54,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: 10,
            ),
            children: [
              _filterPill('ALL', 'All'),
              _filterPill('NEW', 'New Requests'),
              _filterPill('ACTIVE', 'In Progress / Estimated'),
              _filterPill('COMPLETED', 'Completed'),
            ],
          ),
        ),
        Expanded(
          child: bookingsAsync.when(
            loading: () => const GharSewaLoadingView(),
            error: (err, _) => AsyncStateView(
              icon: Icons.wifi_off_rounded,
              isError: true,
              title: 'Failed to load requests',
              message: err.toString(),
              onRetry: () => ref.invalidate(technicianBookingsProvider),
            ),
            data: (bookings) {
              final filtered = bookings.where((b) {
                return switch (_filter) {
                  'NEW' =>
                    b.status == 'REQUESTED' || b.status == 'TECHNICIAN_ASSIGNED',
                  'COMPLETED' => b.status == 'COMPLETED',
                  'ACTIVE' => !{
                      'REQUESTED',
                      'TECHNICIAN_ASSIGNED',
                      'COMPLETED',
                      'CANCELLED',
                      'REJECTED',
                      'TECHNICIAN_DECLINED',
                      'DISPUTED',
                    }.contains(b.status),
                  _ => true,
                };
              }).toList();

              if (filtered.isEmpty) {
                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => ref.refresh(technicianBookingsProvider.future),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    children: const [
                      SizedBox(height: 60),
                      AsyncStateView(
                        icon: Icons.inbox_outlined,
                        title: 'No matching job requests',
                        message:
                            'Verified technicians receive customer booking requests here.',
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () => ref.refresh(technicianBookingsProvider.future),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xs,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, idx) {
                    final b = filtered[idx];
                    return Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          await context.push('/technician/bookings/${b.id}');
                          ref.invalidate(technicianBookingsProvider);
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderSoft),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: const BoxDecoration(
                                  color: AppColors.surfaceSoft,
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(13),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        '${_shortRef(b.id)} • ${b.bookingTypeLabel}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          UrgencyBadge(urgency: b.urgency, compact: true),
                                          const SizedBox(width: 6),
                                          Flexible(child: AppStatusBadge(status: b.status)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        ProfileAvatar(
                                          name: b.customerName.isNotEmpty
                                              ? b.customerName
                                              : 'Customer',
                                          photoUrl: b.customerPhoto,
                                          radius: 17,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            b.customerName.isNotEmpty
                                                ? b.customerName
                                                : 'Customer',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      b.problemName.trim().isNotEmpty
                                          ? '${b.problemName} · ${b.serviceName}'
                                          : b.serviceName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.hearth,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.schedule_rounded,
                                          size: 14,
                                          color: AppColors.textSubtle,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            'Preferred: ${formatPreferredSchedule(b.preferredDatetime)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.location_on_outlined,
                                          size: 14,
                                          color: AppColors.textSubtle,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            b.address.fullLine,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (b.description.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        b.description,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: const BoxDecoration(
                                  border: Border(
                                    top: BorderSide(color: AppColors.borderSoft),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        b.finalPrice != null
                                            ? 'Agreed: NPR ${b.finalPrice}'
                                            : (b.status == 'REQUESTED'
                                                ? 'Action needed'
                                                : 'Manage job'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: b.finalPrice != null
                                              ? AppColors.primary
                                              : (b.status == 'REQUESTED'
                                                  ? AppColors.accent
                                                  : AppColors.textSecondary),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: AppColors.border,
                                        ),
                                      ),
                                      child: const Text(
                                        'Manage',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.hearth,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _filterPill(String key, String label) {
    final selected = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? AppColors.hearth : AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          onTap: () => setState(() => _filter = key),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : AppColors.hearth,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
