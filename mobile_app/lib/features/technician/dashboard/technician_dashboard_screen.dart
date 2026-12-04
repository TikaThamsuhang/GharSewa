import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/technician_repository.dart';
import '../profile/technician_verification_screen.dart';
import '../requests/technician_requests_tab.dart';
import '../services/technician_services_screen.dart';

class TechnicianDashboardScreen extends ConsumerStatefulWidget {
  const TechnicianDashboardScreen({super.key});

  @override
  ConsumerState<TechnicianDashboardScreen> createState() => _TechnicianDashboardScreenState();
}

class _TechnicianDashboardScreenState extends ConsumerState<TechnicianDashboardScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;

    final pages = [
      const _TechnicianOverviewTab(),
      const TechnicianRequestsTab(),
      const TechnicianServicesAndAreasTab(),
      _TechnicianProfileTab(
        name: user?.fullName ?? '',
        phone: user?.phoneNumber ?? '',
        onLogout: () => ref.read(authControllerProvider.notifier).logout(),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('GHARSEWA Technician', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text(
              'Service Provider Portal',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/technician/notifications'),
          ),
        ],
      ),
      body: pages[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.inbox_outlined), selectedIcon: Icon(Icons.inbox), label: 'Requests'),
          NavigationDestination(icon: Icon(Icons.handyman_outlined), selectedIcon: Icon(Icons.handyman), label: 'Services'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class _TechnicianOverviewTab extends ConsumerWidget {
  const _TechnicianOverviewTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(techOwnProfileProvider);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(techOwnProfileProvider.future),
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          profileAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => AsyncStateView(
              icon: Icons.wifi_off_rounded,
              isError: true,
              title: 'Could not load technician profile',
              message: err is ApiException ? err.message : 'Unable to reach GHARSEWA server.',
              onRetry: () => ref.invalidate(techOwnProfileProvider),
            ),
            data: (profile) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Verification Status', style: Theme.of(context).textTheme.titleMedium),
                              AppStatusBadge(status: profile.verificationStatus),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            profile.isVerified
                                ? 'Your profile is verified and visible to customers in Ghorahi.'
                                : 'Upload your citizenship/NID document so GHARSEWA admin can verify your profile before receiving bookings.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          if (profile.verificationNote.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text('Note: ${profile.verificationNote}', style: const TextStyle(color: AppColors.error, fontSize: 13)),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          GharSewaButton(
                            label: profile.isVerified
                                ? 'View Verification Details'
                                : profile.hasIdDocument
                                    ? 'Manage / Resubmit ID Document'
                                    : 'Upload Citizenship / NID',
                            variant: profile.isVerified ? GharSewaButtonVariant.outlined : GharSewaButtonVariant.primary,
                            onPressed: () => context.push('/technician/verification'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: SwitchListTile(
                      title: const Text('Available for Jobs'),
                      subtitle: Text(
                        profile.isAvailable
                            ? 'Shown as Available on your profile'
                            : 'Paused — temporarily marked Busy',
                      ),
                      value: profile.isAvailable,
                      onChanged: (val) async {
                        try {
                          await ref.read(technicianRepositoryProvider).updateOwnProfile(isAvailable: val);
                          ref.invalidate(techOwnProfileProvider);
                        } on ApiException catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                          }
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: _statCard(context, 'Rating', '${profile.averageRating} ★ (${profile.totalReviews})'),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: _statCard(context, 'Services', '${profile.services.length} listed'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.payments_outlined, color: AppColors.primary),
                      title: const Text('Earnings & Payment Records'),
                      subtitle: const Text('View confirmed NPR payments'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/technician/earnings'),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _statCard(BuildContext context, String label, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}

class _TechnicianProfileTab extends ConsumerWidget {
  const _TechnicianProfileTab({
    required this.name,
    required this.phone,
    required this.onLogout,
  });

  final String name;
  final String phone;
  final VoidCallback onLogout;

  Future<void> _editBioDialog(BuildContext context, WidgetRef ref) async {
    final profile = await ref.read(techOwnProfileProvider.future);
    if (!context.mounted) return;
    final bioCtrl = TextEditingController(text: profile.bio);
    final expCtrl = TextEditingController(text: profile.yearsExperience.toString());

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Professional Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: expCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Years of Experience'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: bioCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Professional Bio & Skills'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true) {
      await ref.read(technicianRepositoryProvider).updateOwnProfile(
            bio: bioCtrl.text.trim(),
            yearsExperience: int.tryParse(expCtrl.text.trim()) ?? profile.yearsExperience,
          );
      ref.invalidate(techOwnProfileProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(phone, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined, color: AppColors.primary),
                title: const Text('Edit Bio & Experience'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _editBioDialog(context, ref),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.verified_user_outlined, color: AppColors.primary),
                title: const Text('Identity Verification'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/technician/verification'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.payments_outlined, color: AppColors.primary),
                title: const Text('Earnings & Payments'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/technician/earnings'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.notifications_outlined, color: AppColors.primary),
                title: const Text('Notifications'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/technician/notifications'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        GharSewaButton(
          label: 'Sign Out',
          variant: GharSewaButtonVariant.danger,
          icon: Icons.logout_rounded,
          onPressed: onLogout,
        ),
      ],
    );
  }
}
