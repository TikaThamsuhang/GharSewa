import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/support_contact_launcher.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/guest_auth_prompt.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/customer_repository.dart';
import '../home/categories_list_screen.dart';
import '../models/customer_models.dart';

class TechnicianSearchParams {
  const TechnicianSearchParams({
    this.categorySlug,
    this.serviceId,
    this.search = '',
    this.availableOnly = false,
  });

  final String? categorySlug;
  final String? serviceId;
  final String search;
  final bool availableOnly;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TechnicianSearchParams &&
          categorySlug == other.categorySlug &&
          serviceId == other.serviceId &&
          search == other.search &&
          availableOnly == other.availableOnly;

  @override
  int get hashCode => Object.hash(categorySlug, serviceId, search, availableOnly);
}

class ServiceSearchParams {
  const ServiceSearchParams({this.categorySlug, this.search = ''});

  final String? categorySlug;
  final String search;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceSearchParams &&
          categorySlug == other.categorySlug &&
          search == other.search;

  @override
  int get hashCode => Object.hash(categorySlug, search);
}

final verifiedTechniciansProvider = FutureProvider.autoDispose
    .family<List<PublicTechnicianModel>, TechnicianSearchParams>((ref, params) async {
  return ref.watch(customerRepositoryProvider).fetchVerifiedTechnicians(
        categorySlug: params.categorySlug,
        serviceId: params.serviceId,
        search: params.search,
        availableOnly: params.availableOnly,
      );
});

final searchCategoriesProvider = FutureProvider<List<ServiceCategoryModel>>((ref) {
  return ref.watch(customerRepositoryProvider).fetchCategories();
});

final searchServicesProvider = FutureProvider.autoDispose
    .family<List<ServiceItemModel>, ServiceSearchParams>((ref, params) async {
  return ref.watch(customerRepositoryProvider).fetchServices(
        categorySlug: params.categorySlug,
        search: params.search,
      );
});

const List<String> _quickIssuePrompts = [
  'Pipe leak',
  'Wiring',
  'AC servicing',
  'Water pump',
  'Tap repair',
  'Refrigerator',
  'Switch & socket',
  'Painting',
];

class TechnicianSearchView extends ConsumerStatefulWidget {
  const TechnicianSearchView({super.key, this.initialCategorySlug});

  final String? initialCategorySlug;

  @override
  ConsumerState<TechnicianSearchView> createState() => _TechnicianSearchViewState();
}

class _TechnicianSearchViewState extends ConsumerState<TechnicianSearchView> {
  final _searchCtrl = TextEditingController();
  String? _selectedCategorySlug;
  String? _selectedServiceId;
  bool _availableOnly = false;
  String _submittedSearch = '';

  @override
  void initState() {
    super.initState();
    _selectedCategorySlug = widget.initialCategorySlug;
  }

  @override
  void didUpdateWidget(covariant TechnicianSearchView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategorySlug != oldWidget.initialCategorySlug) {
      _selectedCategorySlug = widget.initialCategorySlug;
      _selectedServiceId = null;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _applyQuickPrompt(String prompt) {
    _searchCtrl.text = prompt;
    setState(() {
      _submittedSearch = prompt;
      _selectedServiceId = null;
    });
  }

  void _clearAll() {
    _searchCtrl.clear();
    setState(() {
      _submittedSearch = '';
      _selectedCategorySlug = null;
      _selectedServiceId = null;
      _availableOnly = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(platformConfigProvider).value ??
        const PlatformConfigModel();
    final isManaged = config.isManaged;
    final isGuest =
        ref.watch(authControllerProvider).status != AuthStatus.authenticated;

    final params = TechnicianSearchParams(
      categorySlug: _selectedCategorySlug,
      serviceId: _selectedServiceId,
      search: _submittedSearch,
      availableOnly: _availableOnly,
    );
    final techsAsync =
        isManaged ? null : ref.watch(verifiedTechniciansProvider(params));
    final categoriesAsync = ref.watch(searchCategoriesProvider);
    final servicesAsync = (isManaged ||
            _selectedCategorySlug != null ||
            _submittedSearch.isNotEmpty)
        ? ref.watch(
            searchServicesProvider(
              ServiceSearchParams(
                categorySlug: _selectedCategorySlug,
                search: _submittedSearch,
              ),
            ),
          )
        : null;

    final hasFilters = _selectedCategorySlug != null ||
        _selectedServiceId != null ||
        _submittedSearch.isNotEmpty ||
        _availableOnly;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Calm warm sand Search Input (Sajilo Sewa Search.jpg inspiration)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            onSubmitted: (val) => setState(() {
              _submittedSearch = val.trim();
              _selectedServiceId = null;
            }),
            decoration: InputDecoration(
              hintText: 'Search pipe leak, wiring, AC, painter...',
              prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primary),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 19),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {
                          _submittedSearch = '';
                          _selectedServiceId = null;
                        });
                      },
                    )
                  : null,
            ),
          ),
        ),

        // Quick-Issue Shortcut Pills when search query & category are blank (wrapped, max 8)
        if (!hasFilters) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Text(
              'TRY SEARCHING',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.7,
                  ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              2,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _quickIssuePrompts
                  .take(8)
                  .map(
                    (prompt) => ActionChip(
                      label: Text(
                        prompt,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.hearth,
                        ),
                      ),
                      backgroundColor: AppColors.surface,
                      side: const BorderSide(color: AppColors.borderSoft),
                      shape: const StadiumBorder(),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onPressed: () => _applyQuickPrompt(prompt),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],

        // Horizontal Category & Availability Strip
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            children: [
              if (!isManaged)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: _FilterPill(
                    label: 'Available now',
                    selected: _availableOnly,
                    selectedColor: AppColors.primary,
                    onTap: () => setState(() => _availableOnly = !_availableOnly),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: _FilterPill(
                  label: 'All trades',
                  selected: _selectedCategorySlug == null,
                  onTap: () => setState(() {
                    _selectedCategorySlug = null;
                    _selectedServiceId = null;
                  }),
                ),
              ),
              ...categoriesAsync.maybeWhen(
                data: (cats) => cats.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: _FilterPill(
                      label: cat.name,
                      selected: _selectedCategorySlug == cat.slug,
                      onTap: () => setState(() {
                        if (_selectedCategorySlug == cat.slug) {
                          _selectedCategorySlug = null;
                        } else {
                          _selectedCategorySlug = cat.slug;
                        }
                        _selectedServiceId = null;
                      }),
                    ),
                  ),
                ),
                orElse: () => const <Widget>[],
              ),
            ],
          ),
        ),

        // Sub-Services Strip when Direct search/category is active
        if (!isManaged && servicesAsync != null)
          servicesAsync.maybeWhen(
            data: (services) {
              if (services.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                    itemCount: services.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      if (idx == 0) {
                        return _FilterPill(
                          label: 'All (${services.length})',
                          selected: _selectedServiceId == null,
                          compact: true,
                          selectedColor: AppColors.accent,
                          onTap: () => setState(() => _selectedServiceId = null),
                        );
                      }
                      final svc = services[idx - 1];
                      final isSelected = _selectedServiceId == svc.id;
                      return _FilterPill(
                        label: svc.name,
                        selected: isSelected,
                        compact: true,
                        selectedColor: AppColors.accent,
                        onTap: () => setState(
                          () => _selectedServiceId = isSelected ? null : svc.id,
                        ),
                      );
                    },
                  ),
                ),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),

        const SizedBox(height: AppSpacing.sm),

        // Results: Managed Service Catalog (with aggregate availability) OR Direct Professionals
        Expanded(
          child: isManaged
              ? servicesAsync!.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  error: (err, _) => AsyncStateView(
                    icon: Icons.wifi_off_rounded,
                    isError: true,
                    title: 'Failed to load services',
                    message: err is ApiException ? err.message : 'Could not fetch services.',
                    onRetry: () => ref.invalidate(searchServicesProvider),
                  ),
                  data: (services) {
                    if (services.isEmpty) {
                      return AsyncStateView(
                        icon: Icons.home_repair_service_outlined,
                        title: 'No matching services',
                        message: 'Try clearing filters or searching another home service.',
                        onRetry: hasFilters ? _clearAll : null,
                      );
                    }
                    return RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: () => ref.refresh(
                        searchServicesProvider(
                          ServiceSearchParams(
                            categorySlug: _selectedCategorySlug,
                            search: _submittedSearch,
                          ),
                        ).future,
                      ),
                      child: Builder(
                        builder: (context) {
                          final config = ref
                                  .watch(platformConfigProvider)
                                  .asData
                                  ?.value ??
                              const PlatformConfigModel();
                          return ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              AppSpacing.xs,
                              AppSpacing.lg,
                              AppSpacing.xl,
                            ),
                            itemCount: services.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.md),
                            itemBuilder: (context, idx) => _ManagedServiceCard(
                              service: services[idx],
                              supportWhatsapp: config.supportWhatsapp,
                              onRequestTap: () {
                                SupportContactLauncher
                                    .showManagedServiceChoiceSheet(
                                  context,
                                  service: services[idx],
                                  supportPhone: config.supportPhone,
                                  supportWhatsapp: config.supportWhatsapp,
                                  onFillBookingForm: () {
                                    if (isGuest) {
                                      showGuestAuthSheet(
                                        context,
                                        actionTitle:
                                            'Sign in to request ${services[idx].name}',
                                      );
                                    } else {
                                      context.push(
                                        '/customer/request/${services[idx].id}',
                                        extra: services[idx],
                                      );
                                    }
                                  },
                                );
                              },
                            ),
                          );
                        },
                      ),
                    );
                  },
                )
              : techsAsync!.when(
            loading: () => ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: 4,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (_, _) => Container(
                height: 102,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderSoft),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(height: 10, width: 90, color: AppColors.surfaceSoft),
                          const SizedBox(height: 8),
                          Container(height: 14, width: 150, color: AppColors.borderSoft),
                          const SizedBox(height: 8),
                          Container(height: 11, width: 120, color: AppColors.surfaceSoft),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            error: (err, _) => AsyncStateView(
              icon: Icons.wifi_off_rounded,
              isError: true,
              title: 'Failed to load technicians',
              message: err is ApiException ? err.message : 'Could not fetch technicians.',
              onRetry: () => ref.invalidate(verifiedTechniciansProvider(params)),
            ),
            data: (techs) {
              if (techs.isEmpty) {
                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => ref.refresh(verifiedTechniciansProvider(params).future),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    children: [
                      const SizedBox(height: 40),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.engineering_outlined,
                            size: 42,
                            color: AppColors.textSubtle,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'No verified technicians match',
                            style: Theme.of(context).textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Try clearing filters or searching another trade in Ghorahi.',
                            style: Theme.of(context).textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                          if (hasFilters) ...[
                            const SizedBox(height: AppSpacing.lg),
                            OutlinedButton.icon(
                              onPressed: _clearAll,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Reset Filters'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                );
              }
              return RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () => ref.refresh(verifiedTechniciansProvider(params).future),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xs,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  itemCount: techs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) => _TechnicianDiscoveryRow(
                    technician: techs[index],
                    highlightedServiceId: _selectedServiceId,
                    onTap: () => context.push('/customer/technicians/${techs[index].id}'),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
    this.selectedColor = AppColors.hearth,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;
  final Color selectedColor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: selected ? selectedColor : AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 11 : 14,
              vertical: compact ? 6 : 8,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 11.5 : 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : AppColors.hearth,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clean row layout inspired by Sajilo Sewa's Category Services list, adapted to verified technicians.
class _TechnicianDiscoveryRow extends StatelessWidget {
  const _TechnicianDiscoveryRow({
    required this.technician,
    required this.onTap,
    this.highlightedServiceId,
  });

  final PublicTechnicianModel technician;
  final String? highlightedServiceId;
  final VoidCallback onTap;

  TechnicianServiceModel? _matchingService() {
    if (technician.services.isEmpty) return null;
    if (highlightedServiceId != null) {
      for (final svc in technician.services) {
        if (svc.serviceId == highlightedServiceId) return svc;
      }
    }
    return technician.services.first;
  }

  @override
  Widget build(BuildContext context) {
    final primarySvc = _matchingService();
    final eyebrow = [
      if (primarySvc != null) primarySvc.categoryName.toUpperCase(),
      if (technician.serviceAreas.isNotEmpty) technician.serviceAreas.first.label.toUpperCase(),
    ].join(' • ');

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderSoft),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Left Rectangular Full-Cover Photo Frame
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderSoft),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: RectangularProfilePhoto(
                      name: technician.fullName,
                      photoUrl: technician.profilePhoto,
                      borderRadius: 11,
                      initialsSize: 15,
                    ),
                  ),
                  if (technician.isVerified)
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: AppColors.surface,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.verified_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 14),

              // Right Information Hierarchy
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            eyebrow.isNotEmpty ? eyebrow : 'VERIFIED PROFESSIONAL',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: AppColors.textSubtle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Row(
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
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: technician.isAvailable
                                    ? AppColors.success
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      technician.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: AppColors.hearth,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    if (primarySvc != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        primarySvc.serviceName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            primarySvc?.priceRangeLabel ?? 'Quote on request',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (technician.totalReviews > 0) ...[
                          const Icon(Icons.star_rounded, size: 14, color: AppColors.accent),
                          const SizedBox(width: 2),
                          Text(
                            '${technician.averageRating} (${technician.totalReviews})',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ] else
                          Text(
                            '${technician.yearsExperience} yrs exp',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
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
      ),
    ),
    );
  }
}

class _ManagedServiceCard extends ConsumerWidget {
  const _ManagedServiceCard({
    required this.service,
    required this.supportWhatsapp,
    required this.onRequestTap,
  });

  final ServiceItemModel service;
  final String supportWhatsapp;
  final VoidCallback onRequestTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final availAsync = ref.watch(serviceAvailabilityProvider(service.id));

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onRequestTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderSoft),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      categoryIconFor(service.categorySlug, service.categoryName),
                      color: AppColors.hearth,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service.categoryName.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: AppColors.textSubtle,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          service.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                color: AppColors.hearth,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                  ),
                  availAsync.when(
                    loading: () => const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 1.8),
                    ),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (avail) {
                      final (bg, fg) = switch (avail.availabilityStatus) {
                        'AVAILABLE' => (AppColors.successSoft, AppColors.success),
                        'LIMITED' => (AppColors.warningSoft, AppColors.warning),
                        _ => (AppColors.surfaceSoft, AppColors.textSecondary),
                      };
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          avail.displayLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: fg,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
              if (service.description.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  service.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    TextButton.icon(
                      onPressed: () => SupportContactLauncher.openWhatsApp(
                        whatsappNumber: supportWhatsapp,
                        message:
                            'Namaste GHARSEWA Support, I would like to enquire about ${service.name}.',
                      ),
                      icon: const Icon(Icons.chat_outlined, size: 15),
                      label: const Text('Enquire on WhatsApp'),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: AppColors.success,
                      ),
                    ),
                    const Text(
                      'Request Service →',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
