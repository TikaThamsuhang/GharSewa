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
import '../../authentication/presentation/auth_controller.dart';

final customerCategoriesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(apiClientProvider);
  try {
    final resp = await client.dio.get(ApiConstants.serviceCategories);
    final raw = client.unwrapData<List<dynamic>>(resp);
    return raw.cast<Map<String, dynamic>>();
  } on DioException catch (e) {
    throw ApiException.fromDioException(e);
  }
});

class CustomerHomeScreen extends ConsumerStatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  ConsumerState<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends ConsumerState<CustomerHomeScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;

    final pages = [
      _CustomerHomeTab(userName: user?.fullName ?? 'Customer'),
      const AsyncStateView(
        icon: Icons.search_rounded,
        title: 'Service & Technician Search',
        message: 'Verified technician discovery and filtering will be wired here next.',
      ),
      const AsyncStateView(
        icon: Icons.receipt_long_outlined,
        title: 'My Bookings',
        message: 'Your QUOTE_REQUIRED and INSPECTION_FIRST bookings will appear here.',
      ),
      _ProfileTab(
        name: user?.fullName ?? '',
        phone: user?.phoneNumber ?? '',
        role: user?.role ?? 'CUSTOMER',
        onLogout: () => ref.read(authControllerProvider.notifier).logout(),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('GHARSEWA', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text(
              'Ghorahi, Dang',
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
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: 'Services'),
          NavigationDestination(icon: Icon(Icons.calendar_today_outlined), selectedIcon: Icon(Icons.calendar_today), label: 'Bookings'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class _CustomerHomeTab extends ConsumerWidget {
  const _CustomerHomeTab({required this.userName});

  final String userName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(customerCategoriesProvider);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(customerCategoriesProvider.future),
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
                Text(
                  'Namaste, $userName',
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  'Trusted local professionals in Ghorahi for plumbing, electrical, appliances & more.',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Available Categories', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          categoriesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => AsyncStateView(
              icon: Icons.wifi_off_rounded,
              isError: true,
              title: 'Could not load services',
              message: err is ApiException ? err.message : 'Unable to fetch service categories.',
              onRetry: () => ref.invalidate(customerCategoriesProvider),
            ),
            data: (categories) {
              if (categories.isEmpty) {
                return const AsyncStateView(
                  icon: Icons.category_outlined,
                  title: 'No categories active yet',
                  message: 'Service categories will appear here once activated by GHARSEWA.',
                );
              }
              return Column(
                children: categories
                    .map(
                      (cat) => Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppColors.primarySoft,
                              child: const Icon(Icons.handyman_outlined, color: AppColors.primary, size: 20),
                            ),
                            title: Text(cat['name']?.toString() ?? ''),
                            subtitle: Text(
                              cat['description']?.toString() ?? '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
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

class _ProfileTab extends StatelessWidget {
  const _ProfileTab({
    required this.name,
    required this.phone,
    required this.role,
    required this.onLogout,
  });

  final String name;
  final String phone;
  final String role;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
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
                const SizedBox(height: AppSpacing.xs),
                Text('Role: $role', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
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
