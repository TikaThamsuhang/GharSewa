import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../customer/models/customer_models.dart';
import '../data/technician_repository.dart';

final technicianBookingsProvider = FutureProvider.autoDispose<List<BookingModel>>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchBookings();
});

class TechnicianRequestsTab extends ConsumerStatefulWidget {
  const TechnicianRequestsTab({super.key});

  @override
  ConsumerState<TechnicianRequestsTab> createState() => _TechnicianRequestsTabState();
}

class _TechnicianRequestsTabState extends ConsumerState<TechnicianRequestsTab> {
  String _filter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final bookingsAsync = ref.watch(technicianBookingsProvider);

    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 8),
            children: [
              _chip('ALL', 'All'),
              _chip('NEW', 'New Requests'),
              _chip('ACTIVE', 'In Progress / Quoted'),
              _chip('COMPLETED', 'Completed'),
            ],
          ),
        ),
        Expanded(
          child: bookingsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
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
                  'NEW' => b.status == 'REQUESTED',
                  'COMPLETED' => b.status == 'COMPLETED',
                  'ACTIVE' => !{'REQUESTED', 'COMPLETED', 'CANCELLED', 'REJECTED', 'DISPUTED'}.contains(b.status),
                  _ => true,
                };
              }).toList();

              if (filtered.isEmpty) {
                return const AsyncStateView(
                  icon: Icons.inbox_outlined,
                  title: 'No matching job requests',
                  message: 'Verified technicians receive customer booking requests here.',
                );
              }

              return RefreshIndicator(
                onRefresh: () => ref.refresh(technicianBookingsProvider.future),
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, idx) {
                    final b = filtered[idx];
                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                        onTap: () async {
                          await context.push('/technician/bookings/${b.id}');
                          ref.invalidate(technicianBookingsProvider);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      b.serviceName,
                                      style: Theme.of(context).textTheme.titleMedium,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  AppStatusBadge(status: b.status),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text('${b.bookingType.replaceAll('_', ' ')} • ${b.address.fullLine}', style: Theme.of(context).textTheme.bodySmall),
                              const SizedBox(height: AppSpacing.xs),
                              Text(b.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                              if (b.finalPrice != null) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  'Confirmed Price: NPR ${b.finalPrice}',
                                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary),
                                ),
                              ],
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

  Widget _chip(String key, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: ChoiceChip(
        label: Text(label),
        selected: _filter == key,
        onSelected: (_) => setState(() => _filter = key),
      ),
    );
  }
}
