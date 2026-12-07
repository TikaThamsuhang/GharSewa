import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/guest_auth_prompt.dart';
import '../../../shared/widgets/profile_avatar.dart';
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

class TechnicianProfileScreen extends ConsumerStatefulWidget {
  const TechnicianProfileScreen({super.key, required this.technicianId});

  final String technicianId;

  @override
  ConsumerState<TechnicianProfileScreen> createState() =>
      _TechnicianProfileScreenState();
}

class _TechnicianProfileScreenState
    extends ConsumerState<TechnicianProfileScreen> {
  int _activeTab = 0;

  String _primaryPriceSummary(PublicTechnicianModel tech) {
    if (tech.services.isEmpty) return 'Quote / Inspection';
    return tech.services.first.priceRangeLabel;
  }

  String _tradesSummary(PublicTechnicianModel tech) {
    final cats = tech.services.map((s) => s.categoryName).toSet().toList();
    if (cats.isEmpty) return '${tech.yearsExperience} yrs experience';
    return '${cats.take(2).join(' • ')} • ${tech.yearsExperience} yrs exp';
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(technicianDetailProvider(widget.technicianId));
    final reviewsAsync = ref.watch(technicianReviewsProvider(widget.technicianId));
    final isGuest =
        ref.watch(authControllerProvider).status != AuthStatus.authenticated;

    return Scaffold(
      body: detailAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => Scaffold(
          appBar: AppBar(
            leadingWidth: 56,
            leading: const GharSewaCircleBackButton(),
            title: const Text('Technician Profile'),
          ),
          body: AsyncStateView(
            icon: Icons.error_outline_rounded,
            isError: true,
            title: 'Technician unavailable',
            message: err.toString(),
            onRetry: () =>
                ref.invalidate(technicianDetailProvider(widget.technicianId)),
          ),
        ),
        data: (tech) {
          final reviewCount = reviewsAsync.value?.length ?? tech.totalReviews;

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    // Hero Emblem Header Band with Floating Circular Back & Availability Pill
                    Container(
                      color: AppColors.primarySoft,
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        MediaQuery.paddingOf(context).top + 8,
                        AppSpacing.lg,
                        22,
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const GharSewaCircleBackButton(),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: tech.isAvailable
                                              ? AppColors.success
                                              : AppColors.textSubtle,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          tech.isAvailable ? 'Available' : 'Busy',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: tech.isAvailable
                                                ? AppColors.success
                                                : AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            height: 176,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: RectangularProfilePhoto(
                              name: tech.fullName,
                              photoUrl: tech.profilePhoto,
                              borderRadius: 15,
                              initialsSize: 28,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Profile Identity, Trust Pills, Headline Price & Pricing Policy
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.lg,
                        AppSpacing.lg,
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tech.fullName,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _tradesSummary(tech),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 12),

                          // GHARSEWA Authoritative Trust Badges
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (tech.isVerified)
                                const _ProfileMicroBadge(
                                  label: 'CITIZENSHIP VERIFIED',
                                  backgroundColor: AppColors.successSoft,
                                  textColor: AppColors.success,
                                ),
                              const _ProfileMicroBadge(
                                label: 'QUOTE OR INSPECTION',
                                backgroundColor: AppColors.accentSoft,
                                textColor: AppColors.accent,
                              ),
                              if (tech.serviceAreas.isNotEmpty)
                                _ProfileMicroBadge(
                                  label: tech.serviceAreas.first.label.toUpperCase(),
                                  backgroundColor: AppColors.primarySoft,
                                  textColor: AppColors.hearth,
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Prominent NPR Price Range + Rating Strip (Book Electrical Consultant style)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Text(
                                  _primaryPriceSummary(tech),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: AppFontFamily.display,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.accent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (tech.totalReviews > 0)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 17,
                                      color: AppColors.accent,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${tech.averageRating} (${tech.totalReviews})',
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.hearth,
                                      ),
                                    ),
                                  ],
                                )
                              else
                                const Text(
                                  'Newly verified',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          Text(
                            'PRICING POLICY',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  letterSpacing: 0.7,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Listed rates are technician estimates in NPR. Final price is confirmed before work begins via itemized quotation approval or on-site inspection agreement.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 18),
                        ],
                      ),
                    ),

                    // Segmented Tab Bar (Overview | Services | Reviews)
                    Container(
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.borderSoft),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ProfileTabButton(
                              label: 'Overview',
                              selected: _activeTab == 0,
                              onTap: () => setState(() => _activeTab = 0),
                            ),
                          ),
                          Expanded(
                            child: _ProfileTabButton(
                              label: 'Services (${tech.services.length})',
                              selected: _activeTab == 1,
                              onTap: () => setState(() => _activeTab = 1),
                            ),
                          ),
                          Expanded(
                            child: _ProfileTabButton(
                              label: 'Reviews ($reviewCount)',
                              selected: _activeTab == 2,
                              onTap: () => setState(() => _activeTab = 2),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Tab Body
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: switch (_activeTab) {
                        0 => _OverviewTabContent(
                            tech: tech,
                            onSeeAllServices: () => setState(() => _activeTab = 1),
                          ),
                        1 => _ServicesTabContent(services: tech.services),
                        _ => _ReviewsTabContent(
                            reviewsAsync: reviewsAsync,
                            onRetry: () => ref.invalidate(
                              technicianReviewsProvider(widget.technicianId),
                            ),
                          ),
                      },
                    ),
                  ],
                ),
              ),

              // Bottom Booking CTA (Preserves Guest Sign-In Gate)
              Container(
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.borderSoft)),
                ),
                child: SafeArea(
                  top: false,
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
                                context.push(
                                  '/customer/book/${tech.id}',
                                  extra: tech,
                                );
                              }
                            },
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ProfileMicroBadge extends StatelessWidget {
  const _ProfileMicroBadge({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: textColor,
        ),
      ),
    );
  }
}

class _ProfileTabButton extends StatelessWidget {
  const _ProfileTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? AppColors.accent : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.hearth : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _OverviewTabContent extends StatelessWidget {
  const _OverviewTabContent({
    required this.tech,
    required this.onSeeAllServices,
  });

  final PublicTechnicianModel tech;
  final VoidCallback onSeeAllServices;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'About this technician',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.hearth,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          tech.bio.isNotEmpty
              ? tech.bio
              : '${tech.fullName} provides verified residential repair and installation services in Ghorahi.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: AppSpacing.lg),

        Text(
          'Service coverage in Ghorahi',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.hearth,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
        if (tech.serviceAreas.isEmpty)
          Text(
            'Ghorahi Sub-Metropolitan City, Dang',
            style: Theme.of(context).textTheme.bodyMedium,
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tech.serviceAreas
                .map(
                  (area) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          area.label,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.hearth,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),

        if (tech.services.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Featured rates',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.hearth,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              TextButton(
                onPressed: onSeeAllServices,
                child: const Text('See all'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ...tech.services.take(2).map(
                (svc) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _ServiceRateRow(svc: svc),
                ),
              ),
        ],
      ],
    );
  }
}

class _ServicesTabContent extends StatelessWidget {
  const _ServicesTabContent({required this.services});

  final List<TechnicianServiceModel> services;

  @override
  Widget build(BuildContext context) {
    if (services.isEmpty) {
      return const Text('No active services listed.');
    }
    return Column(
      children: services
          .map(
            (svc) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _ServiceRateRow(svc: svc),
            ),
          )
          .toList(),
    );
  }
}

class _ServiceRateRow extends StatelessWidget {
  const _ServiceRateRow({required this.svc});

  final TechnicianServiceModel svc;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSoft),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  svc.categoryName.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: AppColors.textSubtle,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  svc.serviceName,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.hearth,
                  ),
                ),
                if (svc.description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    svc.description,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            svc.priceRangeLabel,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewsTabContent extends StatelessWidget {
  const _ReviewsTabContent({
    required this.reviewsAsync,
    required this.onRetry,
  });

  final AsyncValue<List<ReviewModel>> reviewsAsync;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return reviewsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
        ),
      ),
      error: (err, _) => AsyncStateView(
        icon: Icons.wifi_off_rounded,
        isError: true,
        title: 'Failed to load reviews',
        message: err.toString(),
        onRetry: onRetry,
      ),
      data: (reviews) {
        if (reviews.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderSoft),
            ),
            child: const Text(
              'No customer reviews yet.',
              style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
            ),
          );
        }
        return Column(
          children: reviews
              .map(
                (rev) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderSoft),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                rev.customerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.hearth,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 15,
                                  color: AppColors.accent,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '${rev.rating}/5',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.hearth,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (rev.comment.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            rev.comment,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}
