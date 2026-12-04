import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';

class TechnicianSearchParams {
  const TechnicianSearchParams({
    this.categorySlug,
    this.search = '',
    this.availableOnly = false,
  });

  final String? categorySlug;
  final String search;
  final bool availableOnly;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TechnicianSearchParams &&
          categorySlug == other.categorySlug &&
          search == other.search &&
          availableOnly == other.availableOnly;

  @override
  int get hashCode => Object.hash(categorySlug, search, availableOnly);
}

final verifiedTechniciansProvider = FutureProvider.autoDispose
    .family<List<PublicTechnicianModel>, TechnicianSearchParams>((ref, params) async {
  return ref.watch(customerRepositoryProvider).fetchVerifiedTechnicians(
        categorySlug: params.categorySlug,
        search: params.search,
        availableOnly: params.availableOnly,
      );
});

final searchCategoriesProvider = FutureProvider<List<ServiceCategoryModel>>((ref) {
  return ref.watch(customerRepositoryProvider).fetchCategories();
});

class TechnicianSearchView extends ConsumerStatefulWidget {
  const TechnicianSearchView({super.key, this.initialCategorySlug});

  final String? initialCategorySlug;

  @override
  ConsumerState<TechnicianSearchView> createState() => _TechnicianSearchViewState();
}

class _TechnicianSearchViewState extends ConsumerState<TechnicianSearchView> {
  final _searchCtrl = TextEditingController();
  String? _selectedCategorySlug;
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
    if (widget.initialCategorySlug != oldWidget.initialCategorySlug &&
        widget.initialCategorySlug != null) {
      _selectedCategorySlug = widget.initialCategorySlug;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final params = TechnicianSearchParams(
      categorySlug: _selectedCategorySlug,
      search: _submittedSearch,
      availableOnly: _availableOnly,
    );
    final techsAsync = ref.watch(verifiedTechniciansProvider(params));
    final categoriesAsync = ref.watch(searchCategoriesProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
          child: TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            onSubmitted: (val) => setState(() => _submittedSearch = val),
            decoration: InputDecoration(
              hintText: 'Search plumber, electrician, AC...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _submittedSearch = '');
                      },
                    )
                  : null,
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: FilterChip(
                  label: const Text('Available Now'),
                  selected: _availableOnly,
                  onSelected: (v) => setState(() => _availableOnly = v),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ChoiceChip(
                  label: const Text('All Categories'),
                  selected: _selectedCategorySlug == null,
                  onSelected: (_) => setState(() => _selectedCategorySlug = null),
                ),
              ),
              ...categoriesAsync.maybeWhen(
                data: (cats) => cats.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: ChoiceChip(
                      label: Text(cat.name),
                      selected: _selectedCategorySlug == cat.slug,
                      onSelected: (_) => setState(
                        () => _selectedCategorySlug = _selectedCategorySlug == cat.slug ? null : cat.slug,
                      ),
                    ),
                  ),
                ),
                orElse: () => const <Widget>[],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: techsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => AsyncStateView(
              icon: Icons.wifi_off_rounded,
              isError: true,
              title: 'Failed to load technicians',
              message: err.toString(),
              onRetry: () => ref.invalidate(verifiedTechniciansProvider(params)),
            ),
            data: (techs) {
              if (techs.isEmpty) {
                return const AsyncStateView(
                  icon: Icons.engineering_outlined,
                  title: 'No verified technicians found',
                  message: 'Try clearing filters or searching another service category in Ghorahi.',
                );
              }
              return RefreshIndicator(
                onRefresh: () => ref.refresh(verifiedTechniciansProvider(params).future),
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: techs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) => _TechnicianCard(
                    technician: techs[index],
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

class _TechnicianCard extends StatelessWidget {
  const _TechnicianCard({required this.technician, required this.onTap});

  final PublicTechnicianModel technician;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final serviceNames = technician.services.map((s) => s.serviceName).take(3).join(' • ');
    final areasLabel = technician.serviceAreas.map((a) => a.label).take(2).join(', ');

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.primarySoft,
                    child: Text(
                      technician.fullName.isNotEmpty ? technician.fullName[0].toUpperCase() : 'T',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                technician.fullName,
                                style: Theme.of(context).textTheme.titleMedium,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (technician.isVerified) ...[
                              const SizedBox(width: AppSpacing.sm),
                              const VerifiedBadge(),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(Icons.star_rounded, size: 16, color: AppColors.accent),
                            const SizedBox(width: 4),
                            Text(
                              '${technician.averageRating} (${technician.totalReviews})',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Text(
                              '${technician.yearsExperience} yrs exp',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: technician.isAvailable ? AppColors.successSoft : AppColors.border,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    ),
                    child: Text(
                      technician.isAvailable ? 'Available' : 'Busy',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: technician.isAvailable ? AppColors.success : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (serviceNames.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(serviceNames, style: Theme.of(context).textTheme.bodyMedium),
              ],
              if (areasLabel.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 15, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        areasLabel,
                        style: Theme.of(context).textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
