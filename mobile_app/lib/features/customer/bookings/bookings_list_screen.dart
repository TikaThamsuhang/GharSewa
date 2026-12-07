import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';

final customerBookingsProvider = FutureProvider.autoDispose<List<BookingModel>>((ref) {
  return ref.watch(customerRepositoryProvider).fetchBookings();
});

class CustomerBookingsTab extends ConsumerStatefulWidget {
  const CustomerBookingsTab({super.key});

  @override
  ConsumerState<CustomerBookingsTab> createState() => _CustomerBookingsTabState();
}

class _CustomerBookingsTabState extends ConsumerState<CustomerBookingsTab> {
  String _filter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final isGuest = ref.watch(authControllerProvider).status != AuthStatus.authenticated;
    if (isGuest) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.calendar_today_outlined, size: 42, color: AppColors.primary),
              const SizedBox(height: AppSpacing.md),
              Text('Track your home service bookings', style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Sign in to view quotations, inspection schedules, and work progress.',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              GharSewaButton(label: 'Sign In', onPressed: () => context.push('/login')),
              const SizedBox(height: AppSpacing.sm),
              GharSewaButton(
                label: 'Create Account',
                variant: GharSewaButtonVariant.outlined,
                onPressed: () => context.push('/register'),
              ),
            ],
          ),
        ),
      );
    }

    final bookingsAsync = ref.watch(customerBookingsProvider);

    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 8),
            children: [
              _chip('ALL', 'All'),
              _chip('ACTIVE', 'Active'),
              _chip('COMPLETED', 'Completed'),
              _chip('CLOSED', 'Cancelled / Rejected'),
            ],
          ),
        ),
        Expanded(
          child: bookingsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => AsyncStateView(
              icon: Icons.wifi_off_rounded,
              isError: true,
              title: 'Could not load bookings',
              message: err.toString(),
              onRetry: () => ref.invalidate(customerBookingsProvider),
            ),
            data: (bookings) {
              final filtered = bookings.where((b) {
                return switch (_filter) {
                  'COMPLETED' => b.status == 'COMPLETED',
                  'CLOSED' => b.status == 'CANCELLED' || b.status == 'REJECTED' || b.status == 'DISPUTED',
                  'ACTIVE' => !{'COMPLETED', 'CANCELLED', 'REJECTED', 'DISPUTED'}.contains(b.status),
                  _ => true,
                };
              }).toList();

              if (filtered.isEmpty) {
                return const AsyncStateView(
                  icon: Icons.receipt_long_outlined,
                  title: 'No bookings here',
                  message: 'Find a verified technician to request your first home service in Ghorahi.',
                );
              }

              return RefreshIndicator(
                onRefresh: () => ref.refresh(customerBookingsProvider.future),
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final b = filtered[index];
                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                        onTap: () async {
                          await context.push('/customer/bookings/${b.id}');
                          ref.invalidate(customerBookingsProvider);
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
                              Row(
                                children: [
                                  Text(b.technicianName, style: Theme.of(context).textTheme.bodyMedium),
                                  if (b.technicianVerified) ...[
                                    const SizedBox(width: 6),
                                    const VerifiedBadge(),
                                  ],
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                '${b.bookingType.replaceAll('_', ' ')} • ${b.address.label}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (b.finalPrice != null) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  'Agreed Price: NPR ${b.finalPrice}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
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
