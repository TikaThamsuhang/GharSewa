import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/support_contact_launcher.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/guest_auth_prompt.dart';
import '../../../shared/widgets/notification_bell_bar.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../shared/widgets/profile_photo_picker.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../addresses/addresses_screen.dart';
import '../bookings/bookings_list_screen.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';
import '../notifications/notifications_screen.dart';
import '../service_search/technician_search_screen.dart';
import 'categories_list_screen.dart';

final customerCategoriesProvider = FutureProvider<List<ServiceCategoryModel>>((
  ref,
) {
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

  Future<void> _openAllCategories() async {
    final selectedSlug = await context.push<String>('/customer/categories');
    if (selectedSlug != null && selectedSlug.isNotEmpty && mounted) {
      _openCategoryInSearch(selectedSlug);
    }
  }

  AddressModel? _pickDefaultAddress(List<AddressModel> addresses) {
    if (addresses.isEmpty) return null;
    for (final addr in addresses) {
      if (addr.isDefault) return addr;
    }
    return addresses.first;
  }

  void _showLocationQuickSheet(
    BuildContext context,
    List<AddressModel> addresses,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Service Location in Ghorahi',
                  style: Theme.of(sheetCtx).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Saved addresses help match verified technicians serving your Ghorahi ward.',
                  style: Theme.of(sheetCtx).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                if (addresses.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'No saved address yet. Add your Ghorahi ward address for faster bookings.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                else
                  ...addresses
                      .take(3)
                      .map(
                        (addr) => Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: addr.isDefault
                                ? AppColors.primarySoft
                                : AppColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: addr.isDefault
                                ? Border.all(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.35,
                                    ),
                                  )
                                : null,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 18,
                                color: addr.isDefault
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      addr.label.isNotEmpty
                                          ? addr.label
                                          : 'Saved Address',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.hearth,
                                      ),
                                    ),
                                    Text(
                                      addr.fullLine,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (addr.isDefault)
                                const Text(
                                  'Default',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                const SizedBox(height: AppSpacing.md),
                GharSewaButton(
                  label: addresses.isEmpty
                      ? 'Add Address'
                      : 'Manage Saved Addresses',
                  icon: Icons.edit_location_alt_outlined,
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    context.push('/customer/addresses');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _tabTitle(int tabIndex, {required bool isManaged}) {
    return switch (tabIndex) {
      1 => isManaged ? 'Services' : 'Search Services',
      2 => 'My Bookings',
      3 => 'Profile',
      _ => 'GHARSEWA',
    };
  }

  void _refreshTabData(int idx, {required bool isGuest, required bool isManaged}) {
    ref.invalidate(platformConfigProvider);
    switch (idx) {
      case 0:
        ref.invalidate(customerCategoriesProvider);
        if (isManaged) {
          ref.invalidate(searchServicesProvider(const ServiceSearchParams()));
        } else {
          ref.invalidate(
            verifiedTechniciansProvider(const TechnicianSearchParams()),
          );
        }
        if (!isGuest) {
          ref.invalidate(customerBookingsProvider);
          ref.invalidate(customerAddressesProvider);
          ref.invalidate(notificationsListProvider);
        }
        break;
      case 1:
        ref.invalidate(searchCategoriesProvider);
        if (isManaged) {
          ref.invalidate(searchServicesProvider);
        } else {
          ref.invalidate(verifiedTechniciansProvider);
        }
        break;
      case 2:
        if (!isGuest) {
          ref.invalidate(customerBookingsProvider);
        }
        break;
      case 3:
        if (!isGuest) {
          ref.invalidate(customerBookingsProvider);
          ref.invalidate(customerAddressesProvider);
          ref.invalidate(notificationsListProvider);
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      if (prev?.status != next.status && mounted && _tabIndex != 0) {
        setState(() => _tabIndex = 0);
      }
    });

    final authState = ref.watch(authControllerProvider);
    final isGuest = authState.status != AuthStatus.authenticated;
    final user = authState.user;
    final platformConfig = ref.watch(platformConfigProvider).value ??
        const PlatformConfigModel();
    final isManaged = platformConfig.isManaged;

    final addresses = isGuest
        ? const <AddressModel>[]
        : (ref.watch(customerAddressesProvider).value ??
              const <AddressModel>[]);
    final defaultAddress = _pickDefaultAddress(addresses);
    final notifications = isGuest
        ? const <NotificationModel>[]
        : (ref.watch(notificationsListProvider).value ??
              const <NotificationModel>[]);
    final hasUnreadNotifs = notifications.any((n) => !n.isRead);

    final locationChipText = defaultAddress != null
        ? (defaultAddress.wardNumber != null
              ? 'Ghorahi-${defaultAddress.wardNumber}'
              : defaultAddress.city)
        : 'Ghorahi, Dang';

    final bookingsList = isGuest
        ? const <BookingModel>[]
        : (ref.watch(customerBookingsProvider).value ?? const <BookingModel>[]);
    final unreadCount = notifications.where((n) => !n.isRead).length;

    final pages = [
      _CustomerHomeTab(
        userName: isGuest ? 'Guest' : (user?.fullName ?? 'Customer'),
        isGuest: isGuest,
        isManaged: isManaged,
        supportPhone: platformConfig.supportPhone,
        supportWhatsapp: platformConfig.supportWhatsapp,
        activeAddress: defaultAddress,
        locationLabel: locationChipText,
        hasUnreadNotifs: hasUnreadNotifs,
        onLocationTap: () {
          if (isGuest) {
            showGuestAuthSheet(
              context,
              actionTitle: 'Sign in to save Ghorahi addresses',
            );
          } else {
            _showLocationQuickSheet(context, addresses);
          }
        },
        onNotificationsTap: () {
          if (isGuest) {
            showGuestAuthSheet(
              context,
              actionTitle: 'Sign in for notifications',
            );
          } else {
            context.push('/customer/notifications');
          }
        },
        onSeeAllCategoriesTap: _openAllCategories,
        onCategoryTap: _openCategoryInSearch,
        onFindTechnicianTap: () => setState(() => _tabIndex = 1),
      ),
      TechnicianSearchView(initialCategorySlug: _selectedCategorySlug),
      const CustomerBookingsTab(),
      _ProfileTab(
        isGuest: isGuest,
        name: user?.fullName ?? '',
        phone: user?.phoneNumber ?? '',
        profilePhoto: user?.profilePhoto,
        bookings: bookingsList,
        defaultAddress: defaultAddress,
        addressCount: addresses.length,
        unreadNotifsCount: unreadCount,
        onBookingsTap: () => setState(() => _tabIndex = 2),
        onAddressesTap: () => context.push('/customer/addresses'),
        onNotificationsTap: () => context.push('/customer/notifications'),
        onLoginTap: () => context.push('/login'),
        onRegisterTap: () => context.push('/register'),
        onEditPhotoTap: () =>
            pickCropAndUploadProfilePhoto(context: context, ref: ref),
        onRefreshProfile: () async {
          if (isGuest) return;
          ref.invalidate(customerBookingsProvider);
          ref.invalidate(customerAddressesProvider);
          ref.invalidate(notificationsListProvider);
          try {
            await Future.wait([
              ref.read(customerBookingsProvider.future),
              ref.read(customerAddressesProvider.future),
            ]);
          } catch (_) {}
        },
        onLogout: () => ref.read(authControllerProvider.notifier).logout(),
      ),
    ];

    return Scaffold(
      appBar: _tabIndex == 0
          ? null
          : AppBar(
              titleSpacing: AppSpacing.lg,
              title: Text(_tabTitle(_tabIndex, isManaged: isManaged)),
              bottom: const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.borderSoft,
                ),
              ),
              actions: [
                if (_tabIndex == 3 && !isGuest)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: NotificationBellWithPopup(
                      isGuest: isGuest,
                      isTechnician: false,
                      onTap: () => context.push('/customer/notifications'),
                    ),
                  ),
              ],
            ),
      body: pages[_tabIndex],
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.borderSoft)),
        ),
        child: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: (idx) {
            if (_tabIndex != idx) {
              setState(() => _tabIndex = idx);
            }
            _refreshTabData(idx, isGuest: isGuest, isManaged: isManaged);
          },
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: const Icon(Icons.search_rounded),
              selectedIcon: const Icon(Icons.saved_search_rounded),
              label: isManaged ? 'Services' : 'Search',
            ),
            const NavigationDestination(
              icon: Icon(Icons.calendar_today_outlined),
              selectedIcon: Icon(Icons.calendar_today_rounded),
              label: 'Bookings',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerHomeTab extends ConsumerWidget {
  const _CustomerHomeTab({
    required this.userName,
    required this.isGuest,
    required this.isManaged,
    required this.supportPhone,
    required this.supportWhatsapp,
    required this.activeAddress,
    required this.locationLabel,
    required this.hasUnreadNotifs,
    required this.onLocationTap,
    required this.onNotificationsTap,
    required this.onSeeAllCategoriesTap,
    required this.onCategoryTap,
    required this.onFindTechnicianTap,
  });

  final String userName;
  final bool isGuest;
  final bool isManaged;
  final String supportPhone;
  final String supportWhatsapp;
  final AddressModel? activeAddress;
  final String locationLabel;
  final bool hasUnreadNotifs;
  final VoidCallback onLocationTap;
  final VoidCallback onNotificationsTap;
  final VoidCallback onSeeAllCategoriesTap;
  final ValueChanged<String> onCategoryTap;
  final VoidCallback onFindTechnicianTap;

  String get _firstName {
    final trimmed = userName.trim();
    if (trimmed.isEmpty) return 'Neighbor';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  BookingModel? _pickActiveBooking(List<BookingModel> bookings) {
    const terminal = {'COMPLETED', 'CANCELLED', 'REJECTED'};
    for (final b in bookings) {
      if (!terminal.contains(b.status)) return b;
    }
    return null;
  }

  String _activeBookingLabel(String status) {
    switch (status) {
      case 'TECHNICIAN_ASSIGNED':
        return 'Support Assigning Verified Technician';
      case 'TECHNICIAN_ACCEPTED':
      case 'ACCEPTED':
        return 'Technician Confirmed • Next Step Pending';
      case 'ESTIMATE_RECEIVED':
        return 'Price Estimate Being Prepared';
      case 'AWAITING_CUSTOMER_APPROVAL':
      case 'QUOTATION_SENT':
      case 'QUOTED':
        return 'Price Estimate Ready • Review NPR Breakdown';
      case 'DIRECT_AGREEMENT_PROPOSED':
        return 'Price Proposed • Confirm to Proceed';
      case 'INSPECTION_SCHEDULED':
        return 'Inspection Scheduled';
      case 'INSPECTION_COMPLETED':
        return 'Inspection Done • Awaiting Price Estimate';
      case 'IN_PROGRESS':
        return 'Work in Progress';
      case 'WORK_SUBMITTED':
        return 'Work Submitted • Review Photos';
      case 'AWAITING_PAYMENT':
        return 'Work Approved • Complete Online Payment';
      case 'WORK_REJECTED':
        return 'Rework Requested';
      case 'ON_HOLD':
        return 'Booking On Hold';
      case 'DISPUTED':
        return 'Dispute Under Review';
      case 'CONFIRMED':
        return 'Booking Confirmed';
      default:
        return 'Request Received by Support';
    }
  }

  bool _needsCustomerAction(String status) {
    return status == 'QUOTATION_SENT' ||
        status == 'AWAITING_CUSTOMER_APPROVAL' ||
        status == 'QUOTED' ||
        status == 'WORK_SUBMITTED' ||
        status == 'AWAITING_PAYMENT' ||
        status == 'DIRECT_AGREEMENT_PROPOSED' ||
        status == 'DISPUTED';
  }

  List<PublicTechnicianModel> _prioritizeByAddressWard(
    List<PublicTechnicianModel> techs,
    int? ward,
  ) {
    if (ward == null || techs.isEmpty) return techs;
    final matching = <PublicTechnicianModel>[];
    final others = <PublicTechnicianModel>[];
    for (final t in techs) {
      final servesWard = t.serviceAreas.any(
        (a) => a.wardNumber == ward || a.wardNumber == null,
      );
      if (servesWard) {
        matching.add(t);
      } else {
        others.add(t);
      }
    }
    return [...matching, ...others];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(customerCategoriesProvider);
    final bookingsAsync = isGuest ? null : ref.watch(customerBookingsProvider);
    final techniciansAsync = isManaged
        ? null
        : ref.watch(
            verifiedTechniciansProvider(const TechnicianSearchParams()),
          );
    final managedServicesAsync = isManaged
        ? ref.watch(searchServicesProvider(const ServiceSearchParams()))
        : null;

    final bookings = bookingsAsync?.value;
    final activeBooking = bookings != null
        ? _pickActiveBooking(bookings)
        : null;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(platformConfigProvider);
        ref.invalidate(customerCategoriesProvider);
        if (!isGuest) {
          ref.invalidate(customerBookingsProvider);
          ref.invalidate(customerAddressesProvider);
          ref.invalidate(notificationsListProvider);
        }
        if (isManaged) {
          ref.invalidate(searchServicesProvider(const ServiceSearchParams()));
        } else {
          ref.invalidate(
            verifiedTechniciansProvider(const TechnicianSearchParams()),
          );
        }
        await ref.read(customerCategoriesProvider.future);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // Top Hearth Teal Hero Header Band (Sajilo Sewa Guest Home proportion + GHARSEWA Brand)
          SliverToBoxAdapter(
            child: Container(
              color: AppColors.hearth,
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                MediaQuery.paddingOf(context).top + 12,
                AppSpacing.lg,
                20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Material(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: onLocationTap,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.location_on_rounded,
                                    size: 16,
                                    color: AppColors.accent,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      locationLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.hearth,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 17,
                                    color: AppColors.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      NotificationBellWithPopup(
                        isGuest: isGuest,
                        isTechnician: false,
                        boxedSurface: true,
                        onTap: onNotificationsTap,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Namaste, $_firstName',
                    style: const TextStyle(
                      fontFamily: AppFontFamily.display,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isManaged
                        ? 'GHARSEWA Managed home services across Ghorahi, Dang.'
                        : 'Search verified local technicians across Ghorahi, Dang.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: Colors.white.withValues(alpha: 0.86),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Material(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: onFindTechnicianTap,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                              child: Text(
                                'e.g. Tap leak, AC, wiring...',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: AppColors.textSubtle,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: onFindTechnicianTap,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.search_rounded,
                                  size: 18,
                                  color: AppColors.accent,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'Search',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.hearth,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Main Content Canvas
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Conditional Active Booking / Quote Strip (Authenticated users with open work)
                if (activeBooking != null) ...[
                  _ActiveBookingStrip(
                    booking: activeBooking,
                    statusLabel: _activeBookingLabel(activeBooking.status),
                    urgent: _needsCustomerAction(activeBooking.status),
                    onTap: () =>
                        context.push('/customer/bookings/${activeBooking.id}'),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // Browse Categories (4-Column Icon-on-Tinted-Square Grid)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Browse categories',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: onSeeAllCategoriesTap,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('See all'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                categoriesAsync.when(
                  loading: () => GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 8,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 14,
                          childAspectRatio: 0.72,
                        ),
                    itemBuilder: (_, _) => Column(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          height: 10,
                          width: 48,
                          decoration: BoxDecoration(
                            color: AppColors.borderSoft,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  error: (err, _) => Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.borderSoft),
                    ),
                    child: AsyncStateView(
                      icon: Icons.wifi_off_rounded,
                      isError: true,
                      title: 'Could not load categories',
                      message: err is ApiException
                          ? err.message
                          : 'Unable to fetch service categories.',
                      onRetry: () => ref.invalidate(customerCategoriesProvider),
                    ),
                  ),
                  data: (categories) {
                    if (categories.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.borderSoft),
                        ),
                        child: const AsyncStateView(
                          icon: Icons.category_outlined,
                          title: 'No categories active yet',
                          message: 'Service categories will appear here once published.',
                        ),
                      );
                    }
                    final preview = categories.take(8).toList();
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: preview.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 14,
                            childAspectRatio: 0.72,
                          ),
                      itemBuilder: (context, index) {
                        final cat = preview[index];
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => onCategoryTap(cat.slug),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoft,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  categoryIconFor(cat.slug, cat.name),
                                  size: 24,
                                  color: AppColors.hearth,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                cat.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1.18,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),

                const SizedBox(height: AppSpacing.xl),

                if (isManaged) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Popular services',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              'Coordinated & guaranteed by GHARSEWA Support',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: onFindTechnicianTap,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text('Browse all'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  managedServicesAsync!.when(
                    loading: () => const SizedBox(
                      height: 120,
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (services) {
                      final showcase = services.take(8).toList();
                      return SizedBox(
                        height: 152,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: showcase.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(width: 12),
                          itemBuilder: (context, idx) {
                            final svc = showcase[idx];
                            return SizedBox(
                              width: 185,
                              child: Material(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(14),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () {
                                    SupportContactLauncher
                                        .showManagedServiceChoiceSheet(
                                      context,
                                      service: svc,
                                      supportPhone: supportPhone,
                                      supportWhatsapp: supportWhatsapp,
                                      onFillBookingForm: () {
                                        if (isGuest) {
                                          showGuestAuthSheet(
                                            context,
                                            actionTitle:
                                                'Sign in to request ${svc.name}',
                                          );
                                        } else {
                                          context.push(
                                            '/customer/request/${svc.id}',
                                            extra: svc,
                                          );
                                        }
                                      },
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppColors.borderSoft,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 36,
                                              height: 36,
                                              decoration: BoxDecoration(
                                                color: AppColors.primarySoft,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Icon(
                                                categoryIconFor(
                                                  svc.categorySlug,
                                                  svc.categoryName,
                                                ),
                                                size: 18,
                                                color: AppColors.hearth,
                                              ),
                                            ),
                                            const Spacer(),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.successSoft,
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              child: const Text(
                                                'Managed',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.success,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          svc.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.hearth,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          svc.categoryName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        const Spacer(),
                                        const Text(
                                          'Request Service →',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.borderSoft),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.accentSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.support_agent_rounded,
                            color: AppColors.accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Need quick help via Phone or WhatsApp?',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.hearth,
                                ),
                              ),
                              Text(
                                'Call: $supportPhone • WhatsApp: $supportWhatsapp',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () => SupportContactLauncher.openWhatsApp(
                                      whatsappNumber: supportWhatsapp,
                                      message:
                                          'Namaste GHARSEWA Support, I would like to enquire about a home service.',
                                    ),
                                    icon: const Icon(Icons.chat_outlined, size: 15),
                                    label: const Text('Chat with Support'),
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      foregroundColor: AppColors.success,
                                      side: const BorderSide(color: AppColors.success),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => SupportContactLauncher.callPhone(
                                      phoneNumber: supportPhone,
                                    ),
                                    icon: const Icon(Icons.call_outlined, size: 15),
                                    label: const Text('Call Support'),
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // Direct Marketplace Featured Technicians Shelf (Preserved for DIRECT mode)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Featured technicians',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              activeAddress?.wardNumber != null
                                  ? 'Matched to Ghorahi Ward ${activeAddress!.wardNumber}'
                                  : 'ID-verified professionals in Ghorahi',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: onFindTechnicianTap,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text('View more'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  techniciansAsync!.when(
                    loading: () => const SizedBox(
                      height: 140,
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                    error: (_, _) => Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderSoft),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Could not load verified technicians.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => ref.invalidate(
                              verifiedTechniciansProvider(
                                const TechnicianSearchParams(),
                              ),
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                    data: (techs) {
                      final prioritized = _prioritizeByAddressWard(
                        techs,
                        activeAddress?.wardNumber,
                      );
                      if (prioritized.isEmpty) {
                        return Container(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderSoft),
                          ),
                          child: const Text(
                            'Verified technicians will appear here once approved by GHARSEWA.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        );
                      }
                      final showcase = prioritized.take(8).toList();
                      return SizedBox(
                        height: 214,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: showcase.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 14),
                          itemBuilder: (context, idx) {
                            final tech = showcase[idx];
                            return _FeaturedTechTile(
                              technician: tech,
                              onTap: () => context.push(
                                '/customer/technicians/${tech.id}',
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ],

                const SizedBox(height: AppSpacing.xl),

                // Grounded Brand Trust Banner (adapted from Guest Home 2 bottom banner)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.hearth,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Image.asset(
                          'assets/images/main_logo.png',
                          height: 30,
                          fit: BoxFit.contain,
                          semanticLabel: 'GHARSEWA Footer Logo',
                          errorBuilder: (_, _, _) => const SizedBox(height: 30),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Transparent pricing before work starts',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Every listed technician clears Citizenship/ID verification. Compare upfront NPR quotes or start with an on-site inspection.',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: Colors.white.withValues(alpha: 0.82),
                        ),
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveBookingStrip extends StatelessWidget {
  const _ActiveBookingStrip({
    required this.booking,
    required this.statusLabel,
    required this.urgent,
    required this.onTap,
  });

  final BookingModel booking;
  final String statusLabel;
  final bool urgent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accentColor = urgent ? AppColors.accent : AppColors.primary;
    return Material(
      color: urgent ? AppColors.accentSoft : AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: urgent
                  ? AppColors.accent.withValues(alpha: 0.45)
                  : AppColors.borderSoft,
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Container(
                  width: 4,
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(12),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          statusLabel.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: accentColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          booking.isManaged
                              ? '${booking.serviceName} • GHARSEWA Managed'
                              : '${booking.serviceName} • ${booking.technicianName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.hearth,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(right: 10),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Editorial visual tile modeled on Sajilo Sewa's Guest Home 2 horizontal showcase cards.
class _FeaturedTechTile extends StatelessWidget {
  const _FeaturedTechTile({required this.technician, required this.onTap});

  final PublicTechnicianModel technician;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primaryService = technician.services.isNotEmpty
        ? technician.services.first
        : null;
    final wardSummary = technician.serviceAreas.isNotEmpty
        ? technician.serviceAreas.first.label
        : 'Ghorahi, Dang';

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: SizedBox(
        width: 176,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Full-cover rectangular technician photo container
            Container(
              height: 112,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderSoft),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RectangularProfilePhoto(
                    name: technician.fullName,
                    photoUrl: technician.profilePhoto,
                    borderRadius: 11,
                    initialsSize: 16,
                  ),
                  if (technician.isVerified)
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              size: 12,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 3),
                            Text(
                              'Verified',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.hearth,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: technician.isAvailable
                                  ? AppColors.success
                                  : AppColors.textSubtle,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            technician.isAvailable ? 'Available' : 'Busy',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: technician.isAvailable
                                  ? AppColors.success
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Title + Rating Row directly below frame
            Row(
              children: [
                Expanded(
                  child: Text(
                    technician.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.hearth,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                if (technician.totalReviews > 0) ...[
                  const Icon(
                    Icons.star_rounded,
                    size: 13,
                    color: AppColors.accent,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '${technician.averageRating} (${technician.totalReviews})',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ] else
                  Text(
                    '${technician.yearsExperience}y exp',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${primaryService?.serviceName ?? 'Home Services'} • $wardSummary',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              primaryService?.priceRangeLabel ?? 'Quote / inspection',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab({
    required this.isGuest,
    required this.name,
    required this.phone,
    this.profilePhoto,
    required this.bookings,
    required this.defaultAddress,
    required this.addressCount,
    required this.unreadNotifsCount,
    required this.onBookingsTap,
    required this.onAddressesTap,
    required this.onNotificationsTap,
    required this.onLoginTap,
    required this.onRegisterTap,
    required this.onEditPhotoTap,
    required this.onRefreshProfile,
    required this.onLogout,
  });

  final bool isGuest;
  final String name;
  final String phone;
  final String? profilePhoto;
  final List<BookingModel> bookings;
  final AddressModel? defaultAddress;
  final int addressCount;
  final int unreadNotifsCount;
  final VoidCallback onBookingsTap;
  final VoidCallback onAddressesTap;
  final VoidCallback onNotificationsTap;
  final VoidCallback onLoginTap;
  final VoidCallback onRegisterTap;
  final VoidCallback onEditPhotoTap;
  final Future<void> Function() onRefreshProfile;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    if (isGuest) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_outline_rounded,
                    size: 30,
                    color: AppColors.hearth,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Browsing as Guest',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Sign in or create an account to manage your profile photo, save Ghorahi addresses, and track service requests.',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                GharSewaButton(label: 'Sign In', onPressed: onLoginTap),
                const SizedBox(height: AppSpacing.sm),
                GharSewaButton(
                  label: 'Create New Account',
                  variant: GharSewaButtonVariant.outlined,
                  onPressed: onRegisterTap,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final totalCount = bookings.length;
    final activeCount = bookings
        .where(
          (b) => !{
            'COMPLETED',
            'CANCELLED',
            'REJECTED',
            'DISPUTED',
          }.contains(b.status),
        )
        .length;
    final completedCount = bookings
        .where((b) => b.status == 'COMPLETED')
        .length;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefreshProfile,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: [
          // User Header Card with Profile Photo Editing
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderSoft),
            ),
            child: Row(
              children: [
                ProfileAvatar(
                  name: name,
                  photoUrl: profilePhoto,
                  radius: 30,
                  onEditTap: onEditPhotoTap,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isNotEmpty ? name : 'GHARSEWA Customer',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        phone,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Customer Account',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: onEditPhotoTap,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.edit_outlined,
                                    size: 13,
                                    color: AppColors.primary,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Edit Photo',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          // 3-Column Booking Summary Counter Bar (Profile Page 1 counters)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderSoft),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _ProfileStatCell(
                      value: '$totalCount',
                      label: 'TOTAL',
                      valueColor: AppColors.hearth,
                    ),
                  ),
                  const VerticalDivider(width: 1, color: AppColors.borderSoft),
                  Expanded(
                    child: _ProfileStatCell(
                      value: '$activeCount',
                      label: 'ACTIVE',
                      valueColor: AppColors.primary,
                    ),
                  ),
                  const VerticalDivider(width: 1, color: AppColors.borderSoft),
                  Expanded(
                    child: _ProfileStatCell(
                      value: '$completedCount',
                      label: 'COMPLETED',
                      valueColor: AppColors.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // Address Book Section (Profile Page 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Address book',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton(
                onPressed: onAddressesTap,
                child: const Text('Manage addresses →'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onAddressesTap,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderSoft),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        defaultAddress != null
                            ? '${defaultAddress!.label} • ${defaultAddress!.fullLine}'
                            : 'No address saved yet. Tap to add your Ghorahi address.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // Grouped Activity Menu (Profile Page 1 & 2)
          Text(
            'ACTIVITY',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(letterSpacing: 0.7),
          ),
          const SizedBox(height: 8),
          Material(
            color: AppColors.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.borderSoft),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.calendar_today_outlined,
                    color: AppColors.hearth,
                    size: 20,
                  ),
                  title: const Text('Booking history'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$totalCount',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textSubtle,
                      ),
                    ],
                  ),
                  onTap: onBookingsTap,
                ),
                const Divider(height: 1, color: AppColors.borderSoft),
                ListTile(
                  leading: const Icon(
                    Icons.notifications_outlined,
                    color: AppColors.hearth,
                    size: 20,
                  ),
                  title: const Text('Notifications'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (unreadNotifsCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$unreadNotifsCount new',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textSubtle,
                      ),
                    ],
                  ),
                  onTap: onNotificationsTap,
                ),
                const Divider(height: 1, color: AppColors.borderSoft),
                ListTile(
                  leading: const Icon(
                    Icons.location_on_outlined,
                    color: AppColors.hearth,
                    size: 20,
                  ),
                  title: const Text('Saved addresses'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$addressCount',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textSubtle,
                      ),
                    ],
                  ),
                  onTap: onAddressesTap,
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.xl),

          Text(
            'ACCOUNT',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(letterSpacing: 0.7),
          ),
          const SizedBox(height: 8),
          GharSewaButton(
            label: 'Sign Out',
            variant: GharSewaButtonVariant.danger,
            icon: Icons.logout_rounded,
            onPressed: onLogout,
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Image.asset(
              'assets/images/main_logo.png',
              height: 28,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox(height: 28),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileStatCell extends StatelessWidget {
  const _ProfileStatCell({
    required this.value,
    required this.label,
    required this.valueColor,
  });

  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: AppFontFamily.display,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: AppColors.textSubtle,
            ),
          ),
        ],
      ),
    );
  }
}
