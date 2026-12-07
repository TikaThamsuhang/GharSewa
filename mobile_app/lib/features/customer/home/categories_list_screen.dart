import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../models/customer_models.dart';
import 'customer_home_screen.dart';

/// Maps a GHARSEWA service category slug/name to a distinct trade icon.
IconData categoryIconFor(String slug, String name) {
  final key = '$slug $name'.toLowerCase();
  if (key.contains('plumb')) return Icons.water_drop_outlined;
  if (key.contains('electr')) return Icons.bolt_outlined;
  if (key.contains('appliance')) return Icons.kitchen_outlined;
  if (key.contains('ac') || key.contains('refriger')) return Icons.ac_unit_rounded;
  if (key.contains('pump') || key.contains('motor')) return Icons.speed_outlined;
  if (key.contains('carpent')) return Icons.carpenter_outlined;
  if (key.contains('paint')) return Icons.format_paint_outlined;
  if (key.contains('clean')) return Icons.cleaning_services_outlined;
  if (key.contains('maint')) return Icons.home_repair_service_outlined;
  return Icons.handyman_outlined;
}

/// Full list of active GHARSEWA categories, returning the selected category slug when tapped.
class CategoriesListScreen extends ConsumerWidget {
  const CategoriesListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(customerCategoriesProvider);

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: const GharSewaCircleBackButton(),
        title: const Text('Categories'),
      ),
      body: categoriesAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => AsyncStateView(
          icon: Icons.wifi_off_rounded,
          isError: true,
          title: 'Could not load categories',
          message: err is ApiException ? err.message : 'Unable to fetch service categories.',
          onRetry: () => ref.invalidate(customerCategoriesProvider),
        ),
        data: (List<ServiceCategoryModel> categories) {
          if (categories.isEmpty) {
            return const AsyncStateView(
              icon: Icons.category_outlined,
              title: 'No categories active yet',
              message: 'Service categories will appear here once published by GHARSEWA.',
            );
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => ref.refresh(customerCategoriesProvider.future),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                final cat = categories[index];
                return Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => context.pop(cat.slug),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.md,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderSoft),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              categoryIconFor(cat.slug, cat.name),
                              color: AppColors.hearth,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cat.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        color: AppColors.hearth,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                if (cat.description.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    cat.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textSubtle,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
