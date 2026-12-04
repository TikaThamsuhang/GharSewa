import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/technician_repository.dart';
import '../models/technician_models.dart';

final technicianEarningsProvider = FutureProvider.autoDispose<List<PaymentRecordModel>>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchEarnings();
});

class TechnicianEarningsScreen extends ConsumerWidget {
  const TechnicianEarningsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earningsAsync = ref.watch(technicianEarningsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Earnings & Payments')),
      body: earningsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => AsyncStateView(
          icon: Icons.wifi_off_rounded,
          isError: true,
          title: 'Failed to load payment records',
          message: err.toString(),
          onRetry: () => ref.invalidate(technicianEarningsProvider),
        ),
        data: (records) {
          final paidTotal = records
              .where((r) => r.status == 'PAID')
              .fold<double>(0.0, (sum, r) => sum + (double.tryParse(r.amount) ?? 0.0));

          return RefreshIndicator(
            onRefresh: () => ref.refresh(technicianEarningsProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Confirmed Earnings',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'NPR ${paidTotal.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text('Payment Records', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                if (records.isEmpty)
                  const AsyncStateView(
                    icon: Icons.payments_outlined,
                    title: 'No payment records yet',
                    message: 'Confirmed cash payments for your completed bookings will appear here.',
                  )
                else
                  ...records.map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Card(
                        child: ListTile(
                          title: Text(p.serviceName),
                          subtitle: Text('${p.paymentMethod} • ${p.currency} ${p.amount}'),
                          trailing: AppStatusBadge(status: p.status),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
