import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../bookings/bookings_list_screen.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';
import '../service_search/technician_search_screen.dart';

final customerCategoriesProvider = FutureProvider<List<ServiceCategoryModel>>((ref) {
  return ref.watch(customerRepositoryProvider).fetchCategories();
});

class CustomerHomeScreen extends ConsumerStatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  ConsumerState<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends ConsumerState<CustomerHomeScreen> {
  int _tabIndex = 0;
  String? _selectedCategorySlug;

  void _openCategoryInSearch(String slug) {
    setState(() {
      _selectedCategorySlug = slug;
      _tabIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;

    final pages = [
      _CustomerHomeTab(
        userName: user?.fullName ?? 'Customer',
        onCategoryTap: _openCategoryInSearch,
        onFindTechnicianTap: () => setState(() => _tabIndex = 1),
      ),
      TechnicianSearchView(initialCategorySlug: _selectedCategorySlug),
      const CustomerBookingsTab(),
      _ProfileTab(
        name: user?.fullName ?? '',
        phone: user?.phoneNumber ?? '',
        role: user?.role ?? 'CUSTOMER',
        onAddressesTap: () => context.push('/customer/addresses'),
        onNotificationsTap: () => context.push('/customer/notifications'),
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
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/customer/notifications'),
          ),
        ],
      ),
      body: pages[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search_outlined), selectedIcon: Icon(Icons.search), label: 'Find Tech'),
          NavigationDestination(icon: Icon(Icons.calendar_today_outlined), selectedIcon: Icon(Icons.calendar_today), label: 'Bookings'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class _CustomerHomeTab extends ConsumerWidget {
  const _CustomerHomeTab({
    required this.userName,
    required this.onCategoryTap,
    required this.onFindTechnicianTap,
  });

  final String userName;
  final ValueChanged<String> onCategoryTap;
  final VoidCallback onFindTechnicianTap;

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
                  'Trusted verified professionals in Ghorahi for plumbing, electrical, appliances & more.',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: AppSpacing.md),
                ElevatedButton.icon(
                  onPressed: onFindTechnicianTap,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size(0, 40),
                  ),
                  icon: const Icon(Icons.verified_user_outlined, size: 18),
                  label: const Text('Browse Verified Technicians'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Service Categories', style: Theme.of(context).textTheme.titleMedium),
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
                            leading: const CircleAvatar(
                              backgroundColor: AppColors.primarySoft,
                              child: Icon(Icons.handyman_outlined, color: AppColors.primary, size: 20),
                            ),
                            title: Text(cat.name),
                            subtitle: Text(
                              cat.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => onCategoryTap(cat.slug),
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
    required this.onAddressesTap,
    required this.onNotificationsTap,
    required this.onLogout,
  });

  final String name;
  final String phone;
  final String role;
  final VoidCallback onAddressesTap;
  final VoidCallback onNotificationsTap;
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
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.location_on_outlined, color: AppColors.primary),
                title: const Text('Saved Addresses'),
                subtitle: const Text('Manage Ghorahi home & office locations'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onAddressesTap,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.notifications_outlined, color: AppColors.primary),
                title: const Text('Notifications'),
                subtitle: const Text('Booking & quotation updates'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onNotificationsTap,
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
