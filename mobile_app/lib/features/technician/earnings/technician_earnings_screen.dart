import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leadingWidth: 56,
        leading: const Center(child: GharSewaCircleBackButton()),
        title: const Text('Earnings & Payments'),
      ),
      body: earningsAsync.when(
        loading: () => const GharSewaLoadingView(),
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
          final paidCount = records.where((r) => r.status == 'PAID').length;

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => ref.refresh(technicianEarningsProvider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.hearth,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'Cash & Settlement Ledger',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.account_balance_wallet_outlined,
                            color: Colors.white70,
                            size: 20,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Confirmed Earnings',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'NPR ${paidTotal.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontFamily: AppFontFamily.display,
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '$paidCount settled payment${paidCount == 1 ? '' : 's'} • ${records.length} total entries',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'PAYMENT RECORDS',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.textSubtle,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                ),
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
                      child: Material(
                        color: AppColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: AppColors.borderSoft),
                        ),
                        child: ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.receipt_long_outlined,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            p.serviceName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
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
