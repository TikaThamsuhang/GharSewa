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
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/notification_bell_bar.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../shared/widgets/profile_photo_picker.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../customer/data/customer_repository.dart';
import '../../customer/models/customer_models.dart';
import '../../customer/notifications/notifications_screen.dart';
import '../data/technician_repository.dart';
import '../profile/technician_verification_screen.dart';
import '../requests/technician_requests_tab.dart';
import '../services/technician_services_screen.dart';

class TechnicianDashboardScreen extends ConsumerStatefulWidget {
  const TechnicianDashboardScreen({super.key});

  @override
  ConsumerState<TechnicianDashboardScreen> createState() =>
      _TechnicianDashboardScreenState();
}

class _TechnicianDashboardScreenState
    extends ConsumerState<TechnicianDashboardScreen> {
  int _tabIndex = 0;

  String _tabTitle(int idx) {
    return switch (idx) {
      1 => 'Job Requests',
      2 => 'Services & Wards',
      3 => 'Profile',
      _ => 'GHARSEWA Technician',
    };
  }

  void _refreshTabData(int idx) {
    switch (idx) {
      case 0:
        ref.invalidate(techOwnProfileProvider);
        ref.invalidate(technicianBookingsProvider);
        ref.invalidate(notificationsListProvider);
        break;
      case 1:
        ref.invalidate(technicianBookingsProvider);
        ref.invalidate(notificationsListProvider);
        break;
      case 2:
        ref.invalidate(techOwnProfileProvider);
        ref.invalidate(activeServicesCatalogProvider);
        break;
      case 3:
        ref.invalidate(techOwnProfileProvider);
        ref.invalidate(notificationsListProvider);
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

    final user = ref.watch(authControllerProvider).user;

    final pages = [
      _TechnicianOverviewTab(
        onOpenRequests: () => setState(() => _tabIndex = 1),
        onOpenServices: () => setState(() => _tabIndex = 2),
      ),
      const TechnicianRequestsTab(),
      const TechnicianServicesAndAreasTab(),
      _TechnicianProfileTab(
        name: user?.fullName ?? '',
        phone: user?.phoneNumber ?? '',
        profilePhoto: user?.profilePhoto,
        onEditPhotoTap: () async {
          final updated = await pickCropAndUploadProfilePhoto(context: context, ref: ref);
          if (updated) {
            ref.invalidate(techOwnProfileProvider);
          }
        },
        onRefreshProfile: () async {
          ref.invalidate(techOwnProfileProvider);
          ref.invalidate(notificationsListProvider);
          await ref.read(techOwnProfileProvider.future).catchError((_) => throw Exception());
        },
        onLogout: () => ref.read(authControllerProvider.notifier).logout(),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.lg,
        title: _tabIndex == 0
            ? Image.asset(
                'assets/images/main_logo.png',
                height: 30,
                fit: BoxFit.contain,
                semanticLabel: 'GHARSEWA Logo',
                errorBuilder: (_, _, _) => const Text('GHARSEWA'),
              )
            : Text(_tabTitle(_tabIndex)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.borderSoft),
        ),
        actions: [
          NotificationBellWithPopup(
            isGuest: false,
            isTechnician: true,
            onTap: () => context.push('/technician/notifications'),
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
            _refreshTabData(idx);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard_rounded),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.inbox_outlined),
              selectedIcon: Icon(Icons.inbox_rounded),
              label: 'Requests',
            ),
            NavigationDestination(
              icon: Icon(Icons.handyman_outlined),
              selectedIcon: Icon(Icons.handyman_rounded),
              label: 'Services',
            ),
            NavigationDestination(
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

class _TechnicianOverviewTab extends ConsumerWidget {
  const _TechnicianOverviewTab({
    required this.onOpenRequests,
    required this.onOpenServices,
  });

  final VoidCallback onOpenRequests;
  final VoidCallback onOpenServices;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(techOwnProfileProvider);
    final config = ref.watch(platformConfigProvider).asData?.value ??
        const PlatformConfigModel();
    final bookingsCount =
        ref.watch(technicianBookingsProvider).value?.where((b) => b.status == 'REQUESTED').length ?? 0;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(technicianBookingsProvider);
        ref.invalidate(techOwnProfileProvider);
        ref.invalidate(notificationsListProvider);
        await ref.read(techOwnProfileProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: [
          profileAsync.when(
            loading: () => ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 260),
              child: const GharSewaLoadingView(),
            ),
            error: (err, _) => AsyncStateView(
              icon: Icons.wifi_off_rounded,
              isError: true,
              title: 'Could not load technician profile',
              message: err is ApiException
                  ? err.message
                  : 'Unable to reach GHARSEWA server.',
              onRetry: () => ref.invalidate(techOwnProfileProvider),
            ),
            data: (profile) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Operational Hearth Teal Status Card
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.hearth,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ProfileAvatar(
                              name: profile.fullName,
                              photoUrl: profile.profilePhoto,
                              radius: 22,
                              backgroundColor: AppColors.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                profile.fullName.isNotEmpty
                                    ? profile.fullName
                                    : 'Technician Workspace',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: AppFontFamily.display,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              flex: 0,
                              child: AppStatusBadge(status: profile.verificationStatus),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          profile.isVerified
                              ? 'Visible to Ghorahi customers for quote & inspection requests.'
                              : 'Upload your Citizenship / NID so admin can approve your profile.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.white.withValues(alpha: 0.84),
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: profile.isAvailable
                                      ? const Color(0xFF4ADE80)
                                      : Colors.white54,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  profile.isAvailable
                                      ? 'Available for jobs'
                                      : 'Paused (Busy)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              Switch(
                                value: profile.isAvailable,
                                activeThumbColor: Colors.white,
                                activeTrackColor: AppColors.accent,
                                onChanged: (val) async {
                                  try {
                                    await ref
                                        .read(technicianRepositoryProvider)
                                        .updateOwnProfile(isAvailable: val);
                                    ref.invalidate(techOwnProfileProvider);
                                  } on ApiException catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(e.message)),
                                      );
                                    }
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.md),

                  // 3-Column Metrics Strip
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
                            child: _TechStatCell(
                              value: '${profile.averageRating} ★',
                              label: '${profile.totalReviews} REVIEWS',
                              valueColor: AppColors.accent,
                            ),
                          ),
                          const VerticalDivider(
                            width: 1,
                            color: AppColors.borderSoft,
                          ),
                          Expanded(
                            child: _TechStatCell(
                              value: '${profile.services.length}',
                              label: 'SERVICES',
                              valueColor: AppColors.hearth,
                            ),
                          ),
                          const VerticalDivider(
                            width: 1,
                            color: AppColors.borderSoft,
                          ),
                          Expanded(
                            child: _TechStatCell(
                              value: '${profile.serviceAreas.length}',
                              label: 'WARDS',
                              valueColor: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (!profile.isVerified || profile.verificationNote.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderSoft),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Verification Details',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: AppColors.hearth,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          if (profile.verificationNote.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Admin Note: ${profile.verificationNote}',
                              style: const TextStyle(
                                color: AppColors.error,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          GharSewaButton(
                            label: profile.isVerified
                                ? 'View Verification Details'
                                : profile.hasIdDocument
                                    ? 'Manage / Resubmit ID Document'
                                    : 'Upload Citizenship / NID',
                            variant: profile.isVerified
                                ? GharSewaButtonVariant.outlined
                                : GharSewaButtonVariant.primary,
                            onPressed: () =>
                                context.push('/technician/verification'),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: AppSpacing.lg),

                  Text(
                    'OPERATIONS',
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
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
                            Icons.inbox_outlined,
                            color: AppColors.hearth,
                          ),
                          title: const Text('Incoming Job Requests'),
                          subtitle: const Text(
                            'Accept, inspect, quote, and track jobs',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (bookingsCount > 0)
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
                                    '$bookingsCount new',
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
                          onTap: onOpenRequests,
                        ),
                        const Divider(height: 1, color: AppColors.borderSoft),
                        ListTile(
                          leading: const Icon(
                            Icons.payments_outlined,
                            color: AppColors.hearth,
                          ),
                          title: const Text('Earnings & Payment Records'),
                          subtitle: const Text('View confirmed cash settlements'),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textSubtle,
                          ),
                          onTap: () => context.push('/technician/earnings'),
                        ),
                        const Divider(height: 1, color: AppColors.borderSoft),
                        ListTile(
                          leading: const Icon(
                            Icons.handyman_outlined,
                            color: AppColors.hearth,
                          ),
                          title: const Text('Services & Ghorahi Wards'),
                          subtitle: const Text('Update rate ranges & coverage'),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textSubtle,
                          ),
                          onTap: onOpenServices,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderSoft),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'GHARSEWA Support Desk',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.hearth,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Call: ${config.supportPhone} • WhatsApp: ${config.supportWhatsapp}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () =>
                                  SupportContactLauncher.openWhatsApp(
                                whatsappNumber: config.supportWhatsapp,
                                message:
                                    'Namaste GHARSEWA Support, I am a technician (${profile.fullName}) reaching out regarding jobs.',
                              ),
                              icon: const Icon(Icons.chat_outlined, size: 15),
                              label: const Text('WhatsApp Support'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: AppColors.success,
                                side:
                                    const BorderSide(color: AppColors.success),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => SupportContactLauncher.callPhone(
                                phoneNumber: config.supportPhone,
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
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TechStatCell extends StatelessWidget {
  const _TechStatCell({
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppFontFamily.display,
              fontSize: 19,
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

class _TechnicianProfileTab extends ConsumerWidget {
  const _TechnicianProfileTab({
    required this.name,
    required this.phone,
    this.profilePhoto,
    required this.onEditPhotoTap,
    required this.onRefreshProfile,
    required this.onLogout,
  });

  final String name;
  final String phone;
  final String? profilePhoto;
  final VoidCallback onEditPhotoTap;
  final Future<void> Function() onRefreshProfile;
  final VoidCallback onLogout;

  Future<void> _editBioDialog(BuildContext context, WidgetRef ref) async {
    final profile = await ref.read(techOwnProfileProvider.future);
    if (!context.mounted) return;
    final bioCtrl = TextEditingController(text: profile.bio);
    final expCtrl =
        TextEditingController(text: profile.yearsExperience.toString());

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Professional Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: expCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Years of Experience'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: bioCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Professional Bio & Skills',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await ref.read(technicianRepositoryProvider).updateOwnProfile(
            bio: bioCtrl.text.trim(),
            yearsExperience:
                int.tryParse(expCtrl.text.trim()) ?? profile.yearsExperience,
          );
      ref.invalidate(techOwnProfileProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        try {
          await onRefreshProfile();
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      children: [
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
                      name.isNotEmpty ? name : 'GHARSEWA Technician',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(phone, style: Theme.of(context).textTheme.bodyMedium),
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
                            color: AppColors.accentSoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Technician Account',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accent,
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
        const SizedBox(height: AppSpacing.lg),
        Text(
          'PROFILE & ACCOUNT',
          style: Theme.of(context)
              .textTheme
              .labelSmall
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
                leading: const Icon(Icons.edit_outlined, color: AppColors.hearth),
                title: const Text('Edit Bio & Experience'),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSubtle,
                ),
                onTap: () => _editBioDialog(context, ref),
              ),
              const Divider(height: 1, color: AppColors.borderSoft),
              ListTile(
                leading: const Icon(
                  Icons.verified_user_outlined,
                  color: AppColors.hearth,
                ),
                title: const Text('Identity Verification'),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSubtle,
                ),
                onTap: () => context.push('/technician/verification'),
              ),
              const Divider(height: 1, color: AppColors.borderSoft),
              ListTile(
                leading: const Icon(
                  Icons.payments_outlined,
                  color: AppColors.hearth,
                ),
                title: const Text('Earnings & Payments'),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSubtle,
                ),
                onTap: () => context.push('/technician/earnings'),
              ),
              const Divider(height: 1, color: AppColors.borderSoft),
              ListTile(
                leading: const Icon(
                  Icons.notifications_outlined,
                  color: AppColors.hearth,
                ),
                title: const Text('Notifications'),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSubtle,
                ),
                onTap: () => context.push('/technician/notifications'),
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
      ),
    );
  }
}
