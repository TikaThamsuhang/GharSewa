import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/guest_auth_prompt.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';

final technicianDetailProvider =
    FutureProvider.autoDispose.family<PublicTechnicianModel, String>((ref, id) {
  return ref.watch(customerRepositoryProvider).fetchTechnicianPublicDetail(id);
});

final technicianReviewsProvider =
    FutureProvider.autoDispose.family<List<ReviewModel>, String>((ref, id) {
  return ref.watch(customerRepositoryProvider).fetchTechnicianReviews(id);
});

class TechnicianProfileScreen extends ConsumerWidget {
  const TechnicianProfileScreen({super.key, required this.technicianId});

  final String technicianId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(technicianDetailProvider(technicianId));
    final reviewsAsync = ref.watch(technicianReviewsProvider(technicianId));
    final isGuest = ref.watch(authControllerProvider).status != AuthStatus.authenticated;

    return Scaffold(
      appBar: AppBar(title: const Text('Technician Profile')),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => AsyncStateView(
          icon: Icons.error_outline_rounded,
          isError: true,
          title: 'Technician unavailable',
          message: err.toString(),
          onRetry: () => ref.invalidate(technicianDetailProvider(technicianId)),
        ),
        data: (tech) => Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 28,
                                backgroundColor: AppColors.primarySoft,
                                child: Text(
                                  tech.fullName.isNotEmpty ? tech.fullName[0].toUpperCase() : 'T',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 22,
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
                                            tech.fullName,
                                            style: Theme.of(context).textTheme.headlineSmall,
                                          ),
                                        ),
                                        if (tech.isVerified) ...[
                                          const SizedBox(width: AppSpacing.sm),
                                          const VerifiedBadge(),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(Icons.star_rounded, size: 18, color: AppColors.accent),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${tech.averageRating} (${tech.totalReviews} reviews) • ${tech.yearsExperience} yrs exp',
                                          style: Theme.of(context).textTheme.bodyMedium,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (tech.bio.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.md),
                            Text(tech.bio, style: Theme.of(context).textTheme.bodyLarge),
                          ],
                          if (tech.serviceAreas.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs,
                              children: tech.serviceAreas
                                  .map(
                                    (area) => Chip(
                                      avatar: const Icon(Icons.location_on_outlined, size: 16),
                                      label: Text(area.label),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text('Services Offered', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  if (tech.services.isEmpty)
                    const Text('No active services listed.')
                  else
                    ...tech.services.map(
                      (svc) => Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Card(
                          child: ListTile(
                            title: Text(svc.serviceName),
                            subtitle: Text(
                              svc.description.isNotEmpty ? svc.description : svc.categoryName,
                            ),
                            trailing: Text(
                              svc.priceRangeLabel,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xl),
                  Text('Customer Reviews', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  reviewsAsync.when(
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (err, _) => Text('Unable to load reviews: $err'),
                    data: (reviews) {
                      if (reviews.isEmpty) {
                        return const Card(
                          child: Padding(
                            padding: EdgeInsets.all(AppSpacing.lg),
                            child: Text('No customer reviews yet.'),
                          ),
                        );
                      }
                      return Column(
                        children: reviews
                            .map(
                              (rev) => Padding(
                                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                                child: Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(AppSpacing.md),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(rev.customerName, style: Theme.of(context).textTheme.titleMedium),
                                            Row(
                                              children: [
                                                const Icon(Icons.star_rounded, size: 16, color: AppColors.accent),
                                                const SizedBox(width: 2),
                                                Text('${rev.rating}/5'),
                                              ],
                                            ),
                                          ],
                                        ),
                                        if (rev.comment.isNotEmpty) ...[
                                          const SizedBox(height: AppSpacing.xs),
                                          Text(rev.comment, style: Theme.of(context).textTheme.bodyMedium),
                                        ],
                                      ],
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
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: GharSewaButton(
                  label: 'Book Service',
                  icon: Icons.calendar_month_rounded,
                  onPressed: tech.services.isEmpty
                      ? null
                      : () {
                          if (isGuest) {
                            showGuestAuthSheet(
                              context,
                              actionTitle: 'Sign in to book ${tech.fullName}',
                            );
                          } else {
                            context.push('/customer/book/${tech.id}', extra: tech);
                          }
                        },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
