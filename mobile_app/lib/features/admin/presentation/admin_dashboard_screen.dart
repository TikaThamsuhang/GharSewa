import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/gharsewa_text_field.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../customer/data/customer_repository.dart';
import '../../support/data/support_admin_repository.dart';
import '../../support/presentation/support_dashboard_screen.dart';
import '../../technician/models/technician_models.dart';

final adminFinancialSummaryProvider =
    FutureProvider.autoDispose<AdminFinancialSummaryModel>((ref) {
  return ref.watch(supportAdminRepositoryProvider).fetchAdminFinancialSummary();
});

final adminConfigProvider =
    FutureProvider.autoDispose<AdminPlatformConfigModel>((ref) {
  return ref.watch(supportAdminRepositoryProvider).fetchAdminConfig();
});

final adminTechniciansProvider =
    FutureProvider.autoDispose<List<AdminTechnicianSummaryModel>>((ref) {
  return ref.watch(supportAdminRepositoryProvider).fetchAdminTechnicians();
});

final adminPayoutsProvider =
    FutureProvider.autoDispose<List<TechnicianPayoutModel>>((ref) {
  return ref.watch(supportAdminRepositoryProvider).fetchAdminPayouts();
});

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  int _tabIndex = 0;

  void _refreshAll() {
    ref.invalidate(adminFinancialSummaryProvider);
    ref.invalidate(adminConfigProvider);
    ref.invalidate(platformConfigProvider);
    ref.invalidate(adminTechniciansProvider);
    ref.invalidate(adminPayoutsProvider);
    ref.invalidate(supportComplaintsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _OverviewTab(onRefresh: _refreshAll),
      _ConfigAndTeamTab(onRefresh: _refreshAll),
      _TechniciansTab(onRefresh: _refreshAll),
      _PayoutsAndDisputesTab(onRefresh: _refreshAll),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.lg,
        title: const Text('GHARSEWA Admin'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refreshAll,
          ),
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
      ),
      body: tabs[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) {
          setState(() => _tabIndex = idx);
          _refreshAll();
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.analytics_outlined), label: 'Finance'),
          NavigationDestination(icon: Icon(Icons.tune_rounded), label: 'Config'),
          NavigationDestination(icon: Icon(Icons.verified_user_outlined), label: 'Techs'),
          NavigationDestination(icon: Icon(Icons.payments_outlined), label: 'Payouts'),
        ],
      ),
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({required this.onRefresh});
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finAsync = ref.watch(adminFinancialSummaryProvider);
    return finAsync.when(
      loading: () => const GharSewaLoadingView(),
      error: (err, _) => AsyncStateView(
        icon: Icons.wifi_off_rounded,
        isError: true,
        title: 'Failed to load financial summary',
        message: err.toString(),
        onRetry: onRefresh,
      ),
      data: (fin) => ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.hearth,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('GHARSEWA Platform Revenue & Commission',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 6),
                Text(
                  'NPR ${fin.totalCustomerPaymentsNpr}',
                  style: const TextStyle(
                    fontFamily: AppFontFamily.display,
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '5% Commission Earned: NPR ${fin.totalCommissionNpr}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
                Text(
                  'Tech Net Earnings: NPR ${fin.technicianNetEarningsNpr} • Refunds: NPR ${fin.totalRefundsNpr}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.borderSoft),
            ),
            child: Column(
              children: [
                ListTile(
                  title: const Text('Available Technician Balances'),
                  trailing: Text('NPR ${fin.availableBalancesNpr}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                ListTile(
                  title: const Text('Pending Weekly Payouts'),
                  trailing: Text('${fin.pendingPayoutCount} (NPR ${fin.pendingPayoutNpr})'),
                ),
                ListTile(
                  title: const Text('Settled Payouts (Paid)'),
                  trailing: Text('${fin.paidPayoutCount} (NPR ${fin.paidPayoutNpr})'),
                ),
                ListTile(
                  title: const Text('Failed Payouts'),
                  trailing: Text('${fin.failedPayoutCount}'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfigAndTeamTab extends ConsumerStatefulWidget {
  const _ConfigAndTeamTab({required this.onRefresh});
  final VoidCallback onRefresh;

  @override
  ConsumerState<_ConfigAndTeamTab> createState() => _ConfigAndTeamTabState();
}

class _ConfigAndTeamTabState extends ConsumerState<_ConfigAndTeamTab> {
  final _phoneCtrl = TextEditingController();
  final _firstCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _firstCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cfgAsync = ref.watch(adminConfigProvider);
    return cfgAsync.when(
      loading: () => const GharSewaLoadingView(),
      error: (err, _) => Center(child: Text(err.toString())),
      data: (cfg) => ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text('Business Model & Commission', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.borderSoft),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Active Business Model: ${cfg.activeBusinessModel}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('Commission Rate: ${cfg.commissionRatePercent}%'),
                  Text('Commission Basis: ${cfg.commissionBasis}'),
                  Text('Support Phone: ${cfg.supportPhone}'),
                  Text('Support WhatsApp: ${cfg.supportWhatsapp}'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final mode in ['MANAGED', 'DIRECT', 'HYBRID'])
                        ChoiceChip(
                          label: Text(mode),
                          selected: cfg.activeBusinessModel == mode,
                          onSelected: _saving
                              ? null
                              : (_) async {
                                  setState(() => _saving = true);
                                  try {
                                    await ref
                                        .read(supportAdminRepositoryProvider)
                                        .updateAdminConfig(activeBusinessModel: mode);
                                    widget.onRefresh();
                                  } finally {
                                    if (mounted) setState(() => _saving = false);
                                  }
                                },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Create Customer Support Staff',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          GharSewaTextField(controller: _firstCtrl, label: 'Full Name / First Name *'),
          const SizedBox(height: 8),
          GharSewaTextField(
            controller: _phoneCtrl,
            label: 'Phone Number *',
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 8),
          GharSewaTextField(
            controller: _passCtrl,
            label: 'Initial Password (min 8 chars) *',
            isPassword: true,
          ),
          const SizedBox(height: 12),
          GharSewaButton(
            label: 'Provision Support Account',
            isLoading: _saving,
            onPressed: () async {
              if (_firstCtrl.text.trim().isEmpty ||
                  _phoneCtrl.text.trim().length < 10 ||
                  _passCtrl.text.length < 8) {
                return;
              }
              setState(() => _saving = true);
              try {
                await ref.read(supportAdminRepositoryProvider).createSupportUser(
                      phoneNumber: _phoneCtrl.text,
                      password: _passCtrl.text,
                      firstName: _firstCtrl.text,
                    );
                _firstCtrl.clear();
                _phoneCtrl.clear();
                _passCtrl.clear();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Support user provisioned.')),
                  );
                }
              } on ApiException catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
                  );
                }
              } finally {
                if (mounted) setState(() => _saving = false);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _TechniciansTab extends ConsumerWidget {
  const _TechniciansTab({required this.onRefresh});
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final techsAsync = ref.watch(adminTechniciansProvider);
    return techsAsync.when(
      loading: () => const GharSewaLoadingView(),
      error: (err, _) => Center(child: Text(err.toString())),
      data: (list) => ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, idx) {
          final t = list[idx];
          return Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.borderSoft),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(t.fullName,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      AppStatusBadge(status: t.verificationStatus),
                    ],
                  ),
                  Text('${t.phoneNumber} • ${t.yearsExperience} yrs exp'),
                  if (t.idDocumentType.isNotEmpty)
                    Text('ID: ${t.idDocumentType} (${t.idDocumentNumber})'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (t.verificationStatus != 'VERIFIED')
                        ElevatedButton(
                          onPressed: () async {
                            await ref
                                .read(supportAdminRepositoryProvider)
                                .decideTechnicianVerification(t.id, decision: 'VERIFY');
                            onRefresh();
                          },
                          child: const Text('Verify'),
                        ),
                      if (t.verificationStatus != 'SUSPENDED')
                        OutlinedButton(
                          onPressed: () async {
                            await ref
                                .read(supportAdminRepositoryProvider)
                                .decideTechnicianVerification(
                                  t.id,
                                  decision: 'SUSPEND',
                                  note: 'Suspended by Admin',
                                );
                            onRefresh();
                          },
                          child: const Text('Suspend'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PayoutsAndDisputesTab extends ConsumerWidget {
  const _PayoutsAndDisputesTab({required this.onRefresh});
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payoutsAsync = ref.watch(adminPayoutsProvider);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        GharSewaButton(
          label: 'Generate Monday Weekly Payout Batches',
          icon: Icons.payments_outlined,
          onPressed: () async {
            try {
              final created = await ref
                  .read(supportAdminRepositoryProvider)
                  .generateWeeklyPayouts(includeCurrentWeek: true);
              onRefresh();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Generated ${created.length} payout batch(es).')),
                );
              }
            } on ApiException catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
                );
              }
            }
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        payoutsAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (err, _) => Text('Error: $err'),
          data: (payouts) {
            if (payouts.isEmpty) {
              return const AsyncStateView(
                icon: Icons.receipt_long_outlined,
                title: 'No payout batches yet',
                message: 'Tap Generate above to batch settled available technician earnings.',
              );
            }
            return Column(
              children: payouts
                  .map(
                    (p) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.borderSoft),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${p.technicianName} (${p.periodStart} → ${p.periodEnd})',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                AppStatusBadge(status: p.status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Net: NPR ${p.netAmount} • ${p.methodType} ${p.methodSummary}',
                            ),
                            if (p.payoutReference.isNotEmpty)
                              Text('Ref: ${p.payoutReference}',
                                  style: const TextStyle(color: AppColors.success)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                if (p.status == 'PENDING' || p.status == 'FAILED')
                                  OutlinedButton(
                                    onPressed: () async {
                                      await ref
                                          .read(supportAdminRepositoryProvider)
                                          .processPayout(p.id);
                                      onRefresh();
                                    },
                                    child: const Text('Start Processing'),
                                  ),
                                if (p.status == 'PROCESSING') ...[
                                  ElevatedButton(
                                    onPressed: () async {
                                      final refCtrl = TextEditingController();
                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Confirm Payout Paid'),
                                          content: TextField(
                                            controller: refCtrl,
                                            decoration: const InputDecoration(
                                                labelText: 'Bank / Wallet Ref # *'),
                                          ),
                                          actions: [
                                            TextButton(
                                                onPressed: () => Navigator.pop(ctx, false),
                                                child: const Text('Cancel')),
                                            ElevatedButton(
                                                onPressed: () => Navigator.pop(ctx, true),
                                                child: const Text('Mark Paid')),
                                          ],
                                        ),
                                      );
                                      if (ok == true && refCtrl.text.trim().isNotEmpty) {
                                        await ref
                                            .read(supportAdminRepositoryProvider)
                                            .markPayoutPaid(
                                              p.id,
                                              transactionReference: refCtrl.text,
                                            );
                                        onRefresh();
                                      }
                                    },
                                    child: const Text('Mark Paid'),
                                  ),
                                  OutlinedButton(
                                    onPressed: () async {
                                      await ref
                                          .read(supportAdminRepositoryProvider)
                                          .markPayoutFailed(p.id, 'Transfer failed; retry next run');
                                      onRefresh();
                                    },
                                    child: const Text('Mark Failed'),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}
