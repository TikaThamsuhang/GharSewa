import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/gharsewa_text_field.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../customer/data/customer_repository.dart';
import '../../customer/models/customer_models.dart';
import '../data/technician_repository.dart';
import '../models/technician_models.dart';

final technicianEarningsProvider = FutureProvider.autoDispose<List<PaymentRecordModel>>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchEarnings();
});

final technicianManagedEarningsProvider =
    FutureProvider.autoDispose<TechnicianEarningsBundle>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchManagedEarnings();
});

final technicianManagedPayoutsProvider =
    FutureProvider.autoDispose<List<TechnicianPayoutModel>>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchManagedPayouts();
});

final technicianPayoutMethodsProvider =
    FutureProvider.autoDispose<List<TechnicianPayoutMethodModel>>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchPayoutMethods();
});

class TechnicianEarningsScreen extends ConsumerWidget {
  const TechnicianEarningsScreen({super.key});

  Future<void> _openPayoutMethodSheet(BuildContext context, WidgetRef ref) async {
    String methodType = 'BANK_TRANSFER';
    final holderCtrl = TextEditingController();
    final bankCtrl = TextEditingController();
    final branchCtrl = TextEditingController();
    final accCtrl = TextEditingController();
    final walletCtrl = TextEditingController();
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Preferred Payout Method', style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: methodType,
                  decoration: const InputDecoration(labelText: 'Payout Channel'),
                  items: const [
                    DropdownMenuItem(value: 'BANK_TRANSFER', child: Text('Bank Transfer')),
                    DropdownMenuItem(value: 'ESEWA', child: Text('eSewa Wallet')),
                    DropdownMenuItem(value: 'KHALTI', child: Text('Khalti Wallet')),
                  ],
                  onChanged: (v) => setSheetState(() => methodType = v ?? 'BANK_TRANSFER'),
                ),
                const SizedBox(height: AppSpacing.sm),
                GharSewaTextField(
                  controller: holderCtrl,
                  label: 'Account Holder Full Name *',
                ),
                const SizedBox(height: AppSpacing.sm),
                if (methodType == 'BANK_TRANSFER') ...[
                  GharSewaTextField(controller: bankCtrl, label: 'Bank Name *'),
                  const SizedBox(height: AppSpacing.sm),
                  GharSewaTextField(controller: branchCtrl, label: 'Branch (Optional)'),
                  const SizedBox(height: AppSpacing.sm),
                  GharSewaTextField(controller: accCtrl, label: 'Account Number *'),
                ] else
                  GharSewaTextField(
                    controller: walletCtrl,
                    label: '$methodType Phone / Wallet ID *',
                  ),
                const SizedBox(height: AppSpacing.md),
                GharSewaButton(
                  label: 'Save Payout Method',
                  isLoading: saving,
                  onPressed: () async {
                    if (holderCtrl.text.trim().isEmpty) return;
                    setSheetState(() => saving = true);
                    try {
                      await ref.read(technicianRepositoryProvider).savePayoutMethod(
                            methodType: methodType,
                            accountHolderName: holderCtrl.text,
                            bankName: bankCtrl.text,
                            branchName: branchCtrl.text,
                            accountNumber: accCtrl.text,
                            walletNumber: walletCtrl.text,
                          );
                      ref.invalidate(technicianPayoutMethodsProvider);
                      if (ctx.mounted) Navigator.pop(ctx);
                    } on ApiException catch (e) {
                      setSheetState(() => saving = false);
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
                        );
                      }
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
  Widget build(BuildContext context, WidgetRef ref) {
    final configAsync = ref.watch(platformConfigProvider);
    if (configAsync.isLoading && !configAsync.hasValue) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          leadingWidth: 56,
          leading: const Center(child: GharSewaCircleBackButton()),
          title: const Text('Earnings'),
        ),
        body: const GharSewaLoadingView(),
      );
    }
    final config = configAsync.value ?? const PlatformConfigModel();
    if (!config.isManaged) {
      return _DirectTechnicianEarningsView();
    }
    final managedAsync = ref.watch(technicianManagedEarningsProvider);
    final payoutsAsync = ref.watch(technicianManagedPayoutsProvider);
    final methodsAsync = ref.watch(technicianPayoutMethodsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leadingWidth: 56,
        leading: const Center(child: GharSewaCircleBackButton()),
        title: const Text('Earnings & Weekly Payouts'),
      ),
      body: managedAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => AsyncStateView(
          icon: Icons.wifi_off_rounded,
          isError: true,
          title: 'Failed to load earnings',
          message: err.toString(),
          onRetry: () {
            ref.invalidate(technicianManagedEarningsProvider);
            ref.invalidate(technicianManagedPayoutsProvider);
          },
        ),
        data: (bundle) {
          final payouts = payoutsAsync.value ?? const <TechnicianPayoutModel>[];
          final methods = methodsAsync.value ?? const <TechnicianPayoutMethodModel>[];
          final defaultMethod =
              methods.where((m) => m.isDefault).firstOrNull ?? methods.firstOrNull;

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async {
              ref.invalidate(technicianManagedEarningsProvider);
              ref.invalidate(technicianManagedPayoutsProvider);
              ref.invalidate(technicianPayoutMethodsProvider);
              await ref.read(technicianManagedEarningsProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                // Net Earnings + 5% Commission Breakdown Header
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
                                'Monday Weekly Settlement (Mon–Sun)',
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
                          const Icon(
                            Icons.account_balance_wallet_outlined,
                            color: Colors.white70,
                            size: 20,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Net Technician Earnings',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'NPR ${bundle.netTotal}',
                        style: const TextStyle(
                          fontFamily: AppFontFamily.display,
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Gross: NPR ${bundle.grossTotal}',
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '5% Commission: NPR ${bundle.commissionTotal}',
                              textAlign: TextAlign.end,
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Available: NPR ${bundle.availableNetTotal} • Paid: NPR ${bundle.paidNetTotal}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),

                // Preferred Payout Method Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderSoft),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.account_balance_outlined, color: AppColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Preferred Payout Method',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              defaultMethod != null
                                  ? '${defaultMethod.accountHolderName} (${defaultMethod.displaySummary})'
                                  : 'Not configured yet (Bank Transfer / eSewa / Khalti)',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.hearth,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => _openPayoutMethodSheet(context, ref),
                        child: Text(defaultMethod == null ? 'Set Up' : 'Update'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),
                Text(
                  'WEEKLY PAYOUT BATCHES',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.textSubtle,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (payouts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: AppSpacing.lg),
                    child: Text(
                      'No weekly payouts processed yet. Available earnings are batched every Monday.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                  )
                else
                  ...payouts.map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Container(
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
                                    '${p.periodStart} → ${p.periodEnd}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.hearth,
                                    ),
                                  ),
                                ),
                                AppStatusBadge(status: p.status),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Net Paid: NPR ${p.netAmount} (Gross NPR ${p.grossAmount} − Fee NPR ${p.commissionAmount})',
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                            if (p.payoutReference.isNotEmpty)
                              Text(
                                'Ref: ${p.payoutReference}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.success,
                                ),
                              ),
                            if (p.failureReason.isNotEmpty)
                              Text(
                                'Failure note: ${p.failureReason}',
                                style: const TextStyle(fontSize: 12, color: AppColors.error),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),

                const SizedBox(height: AppSpacing.xl),
                Text(
                  'JOB EARNINGS LEDGER',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.textSubtle,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (bundle.results.isEmpty)
                  const AsyncStateView(
                    icon: Icons.payments_outlined,
                    title: 'No earnings recorded yet',
                    message:
                        'Verified online customer payments create job earnings here automatically.',
                  )
                else
                  ...bundle.results.map(
                    (e) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Material(
                        color: AppColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: AppColors.borderSoft),
                        ),
                        child: ListTile(
                          title: Text(
                            e.bookingServiceName.isNotEmpty
                                ? e.bookingServiceName
                                : 'Completed Booking',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Gross NPR ${e.grossAmount} − ${e.commissionRatePercent}% (NPR ${e.commissionAmount}) = Net NPR ${e.netEarning}',
                          ),
                          trailing: AppStatusBadge(status: e.status),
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

class _DirectTechnicianEarningsView extends ConsumerWidget {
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
                      const Text(
                        'Confirmed Earnings',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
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
                      const SizedBox(height: 8),
                      Text(
                        '$paidCount settled payment${paidCount == 1 ? '' : 's'}',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                if (records.isEmpty)
                  const AsyncStateView(
                    icon: Icons.payments_outlined,
                    title: 'No payment records yet',
                    message:
                        'Verified online and cash payments for your completed bookings will appear here.',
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
