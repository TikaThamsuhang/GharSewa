import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/support_contact_launcher.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/urgency_badge.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';

final customerBookingsProvider = FutureProvider.autoDispose<List<BookingModel>>((ref) {
  return ref.watch(customerRepositoryProvider).fetchBookings();
});

class CustomerBookingsTab extends ConsumerStatefulWidget {
  const CustomerBookingsTab({super.key});

  @override
  ConsumerState<CustomerBookingsTab> createState() => _CustomerBookingsTabState();
}

class _CustomerBookingsTabState extends ConsumerState<CustomerBookingsTab> {
  String _filter = 'ALL';

  String _shortRef(String id) {
    final cleaned = id.replaceAll('-', '');
    if (cleaned.length <= 6) return '#${cleaned.toUpperCase()}';
    return '#${cleaned.substring(0, 6).toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final isGuest =
        ref.watch(authControllerProvider).status != AuthStatus.authenticated;
    if (isGuest) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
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
                  Icons.calendar_today_outlined,
                  size: 30,
                  color: AppColors.hearth,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Track your home service bookings',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Sign in to review itemised NPR price estimates, inspection schedules, and work progress.',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              GharSewaButton(
                label: 'Sign In',
                onPressed: () => context.push('/login'),
              ),
              const SizedBox(height: AppSpacing.sm),
              GharSewaButton(
                label: 'Create Account',
                variant: GharSewaButtonVariant.outlined,
                onPressed: () => context.push('/register'),
              ),
            ],
          ),
        ),
      );
    }

    final bookingsAsync = ref.watch(customerBookingsProvider);
    final config = ref.watch(platformConfigProvider).asData?.value ??
        const PlatformConfigModel();

    return Column(
      children: [
        // Filter Pill Row (My Booking calm style)
        SizedBox(
          height: 54,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: 10,
            ),
            children: [
              _filterPill('ALL', 'All'),
              _filterPill('ACTIVE', 'Active'),
              _filterPill('COMPLETED', 'Completed'),
              _filterPill('CLOSED', 'Cancelled / Closed'),
            ],
          ),
        ),
        Expanded(
          child: bookingsAsync.when(
            loading: () => const GharSewaLoadingView(),
            error: (err, _) => AsyncStateView(
              icon: Icons.wifi_off_rounded,
              isError: true,
              title: 'Could not load bookings',
              message: err.toString(),
              onRetry: () => ref.invalidate(customerBookingsProvider),
            ),
            data: (bookings) {
              final filtered = bookings.where((b) {
                return switch (_filter) {
                  'COMPLETED' => b.status == 'COMPLETED',
                  'CLOSED' =>
                    b.status == 'CANCELLED' ||
                        b.status == 'REJECTED' ||
                        b.status == 'DISPUTED',
                  'ACTIVE' => !{
                      'COMPLETED',
                      'CANCELLED',
                      'REJECTED',
                      'DISPUTED',
                    }.contains(b.status),
                  _ => true,
                };
              }).toList();

              if (filtered.isEmpty) {
                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => ref.refresh(customerBookingsProvider.future),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    children: [
                      const SizedBox(height: 60),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: const BoxDecoration(
                                color: AppColors.surfaceSoft,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.receipt_long_outlined,
                                size: 30,
                                color: AppColors.textSubtle,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'No bookings yet',
                              style: Theme.of(context).textTheme.headlineSmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Find a verified technician from Home and your price estimates and jobs will appear here.',
                              style: Theme.of(context).textTheme.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () => ref.refresh(customerBookingsProvider.future),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xs,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final b = filtered[index];
                    return Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          await context.push('/customer/bookings/${b.id}');
                          ref.invalidate(customerBookingsProvider);
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderSoft),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Top Reference & Status Strip (My Booking.jpg pattern)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: const BoxDecoration(
                                  color: AppColors.surfaceSoft,
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(13),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _shortRef(b.id),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          UrgencyBadge(urgency: b.urgency, compact: true),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: AppStatusBadge(status: b.status),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Main Service & Technician Body
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (b.isManaged)
                                      const CircleAvatar(
                                        radius: 25,
                                        backgroundColor: AppColors.primarySoft,
                                        child: Icon(
                                          Icons.verified_user_outlined,
                                          color: AppColors.primary,
                                          size: 24,
                                        ),
                                      )
                                    else
                                      ProfileAvatar(
                                        name: b.technicianName.isNotEmpty
                                            ? b.technicianName
                                            : 'Assigned Pro',
                                        photoUrl: b.technicianPhoto,
                                        radius: 25,
                                        backgroundColor: b.technicianName.isNotEmpty
                                            ? AppColors.hearth
                                            : AppColors.textSubtle,
                                      ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            b.problemName.trim().isNotEmpty
                                                ? '${b.problemName} · ${b.serviceName}'
                                                : b.serviceName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.hearth,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Row(
                                            children: [
                                              if (b.technicianVerified || b.isManaged) ...[
                                                const Icon(
                                                  Icons.verified_rounded,
                                                  size: 13.5,
                                                  color: AppColors.primary,
                                                ),
                                                const SizedBox(width: 4),
                                              ],
                                              Flexible(
                                                child: Text(
                                                  b.isManaged
                                                      ? (b.technicianName.isNotEmpty
                                                          ? b.technicianName
                                                          : 'GHARSEWA Managed Support')
                                                      : b.technicianName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.calendar_today_outlined,
                                                size: 13,
                                                color: AppColors.textSubtle,
                                              ),
                                              const SizedBox(width: 5),
                                              Expanded(
                                                child: Text(
                                                  '${b.bookingTypeLabel} · ${formatPreferredSchedule(b.preferredDatetime)}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.location_on_outlined,
                                                size: 13,
                                                color: AppColors.textSubtle,
                                              ),
                                              const SizedBox(width: 5),
                                              Expanded(
                                                child: Text(
                                                  b.address.fullLine,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        AppColors.textSecondary,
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

                              // Bottom Price & Details Row
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: const BoxDecoration(
                                  border: Border(
                                    top: BorderSide(color: AppColors.borderSoft),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            b.finalPrice != null
                                                ? 'NPR ${b.finalPrice}'
                                                : (b.bookingType ==
                                                        'QUOTE_REQUIRED'
                                                    ? 'Awaiting price estimate'
                                                    : 'Inspection flow'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: b.finalPrice != null
                                                  ? AppColors.accent
                                                  : AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.surface,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border.all(
                                                color: AppColors.border),
                                          ),
                                          child: const Text(
                                            'Details',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.hearth,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton.icon(
                                        onPressed: () =>
                                            SupportContactLauncher.openWhatsApp(
                                          whatsappNumber: config.supportWhatsapp,
                                          message:
                                              'Namaste GHARSEWA Support, I need assistance with Booking ${_shortRef(b.id)} (${b.serviceName}).',
                                        ),
                                        icon: const Icon(Icons.chat_outlined,
                                            size: 14),
                                        label: const Text(
                                            'Contact Support on WhatsApp'),
                                        style: TextButton.styleFrom(
                                          padding: EdgeInsets.zero,
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          foregroundColor: AppColors.success,
                                        ),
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
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _filterPill(String key, String label) {
    final selected = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? AppColors.hearth : AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          onTap: () => setState(() => _filter = key),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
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
