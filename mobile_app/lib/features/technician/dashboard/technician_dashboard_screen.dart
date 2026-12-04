import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../authentication/presentation/auth_controller.dart';

final technicianProfileProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final client = ref.watch(apiClientProvider);
  try {
    final resp = await client.dio.get(ApiConstants.technicianProfile);
    return client.unwrapData<Map<String, dynamic>>(resp);
  } on DioException catch (e) {
    throw ApiException.fromDioException(e);
  }
});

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
      const AsyncStateView(
        icon: Icons.assignment_outlined,
        title: 'Incoming Job Requests',
        message: 'Customer requests, inspections, and quotations will appear here next.',
      ),
      const AsyncStateView(
        icon: Icons.build_circle_outlined,
        title: 'My Services & Areas',
        message: 'Manage your listed services and Ghorahi service areas here.',
      ),
      ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user?.fullName ?? '', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(user?.phoneNumber ?? '', style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          GharSewaButton(
            label: 'Sign Out',
            variant: GharSewaButtonVariant.danger,
            icon: Icons.logout_rounded,
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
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
    final profileAsync = ref.watch(technicianProfileProvider);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(technicianProfileProvider.future),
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
              onRetry: () => ref.invalidate(technicianProfileProvider),
            ),
            data: (profile) {
              final status = profile['verification_status']?.toString() ?? 'PENDING_VERIFICATION';
              final isVerified = profile['is_verified'] == true;
              final note = profile['verification_note']?.toString() ?? '';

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
                              AppStatusBadge(status: status),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            isVerified
                                ? 'Your profile is verified and visible to customers in Ghorahi.'
                                : 'Upload your citizenship/NID document so GHARSEWA admin can verify your profile before receiving bookings.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          if (note.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text('Note: $note', style: const TextStyle(color: AppColors.error, fontSize: 13)),
                          ],
                        ],
                      ),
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
}
