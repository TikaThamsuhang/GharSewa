import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/gharsewa_text_field.dart';
import '../../customer/home/categories_list_screen.dart';
import '../../customer/models/customer_models.dart';
import '../data/technician_repository.dart';
import '../models/technician_models.dart';
import '../profile/technician_verification_screen.dart';

final activeServicesCatalogProvider = FutureProvider<List<ServiceCatalogItemModel>>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchAllActiveServices();
});

final technicianSchedulesProvider =
    FutureProvider.autoDispose<List<TechnicianScheduleModel>>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchSchedules();
});

final technicianUnavailablePeriodsProvider =
    FutureProvider.autoDispose<List<TechnicianUnavailablePeriodModel>>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchUnavailablePeriods();
});

class TechnicianServicesAndAreasTab extends ConsumerWidget {
  const TechnicianServicesAndAreasTab({super.key});

  Future<void> _confirmAndDeleteService(
    BuildContext context,
    WidgetRef ref,
    TechnicianServiceModel svc,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Service?'),
        content: SingleChildScrollView(
          child: Text(
            'Remove "${svc.serviceName}" from your offered services? Customers will no longer see this service on your profile.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(technicianRepositoryProvider).deleteServiceOffering(svc.id);
      ref.invalidate(techOwnProfileProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Removed ${svc.serviceName}.')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _openServiceFormSheet(
    BuildContext context,
    WidgetRef ref, {
    TechnicianServiceModel? existing,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _ServiceOfferFormSheet(existing: existing),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(techOwnProfileProvider);
    final schedulesAsync = ref.watch(technicianSchedulesProvider);
    final unavailableAsync = ref.watch(technicianUnavailablePeriodsProvider);

    return profileAsync.when(
      loading: () => const GharSewaLoadingView(),
      error: (err, _) => AsyncStateView(
        icon: Icons.wifi_off_rounded,
        isError: true,
        title: 'Failed to load services',
        message: err.toString(),
        onRetry: () => ref.invalidate(techOwnProfileProvider),
      ),
      data: (profile) => RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.refresh(techOwnProfileProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'My Offered Services',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontFamily: AppFontFamily.display,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _openServiceFormSheet(context, ref),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Service'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (profile.services.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderSoft),
                ),
                child: const Text(
                  'No services listed yet. Add services so customers can book you.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              ...profile.services.map(
                (svc) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppColors.borderSoft),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              categoryIconFor(svc.categorySlug, svc.categoryName),
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  svc.serviceName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.hearth,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${svc.categoryName} • ${svc.priceRangeLabel}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                if (svc.description.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    svc.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: AppColors.textSubtle,
                                        ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit Service',
                                constraints: const BoxConstraints(
                                  minWidth: 36,
                                  minHeight: 36,
                                ),
                                padding: const EdgeInsets.all(6),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                                onPressed: () => _openServiceFormSheet(
                                  context,
                                  ref,
                                  existing: svc,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Delete Service',
                                constraints: const BoxConstraints(
                                  minWidth: 36,
                                  minHeight: 36,
                                ),
                                padding: const EdgeInsets.all(6),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: AppColors.error,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    _confirmAndDeleteService(context, ref, svc),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Service Areas',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontFamily: AppFontFamily.display,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showAddAreaSheet(context, ref),
                  icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                  label: const Text('Add Area'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (profile.serviceAreas.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderSoft),
                ),
                child: const Text(
                  'No service areas added yet (e.g. Ghorahi, Dang).',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              ...profile.serviceAreas.map(
                (area) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppColors.borderSoft),
                    ),
                    child: ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.location_on_outlined,
                          color: AppColors.hearth,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        area.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: IconButton(
                        tooltip: 'Delete Area',
                        icon: const Icon(Icons.delete_outline, color: AppColors.error),
                        onPressed: () async {
                          await ref.read(technicianRepositoryProvider).deleteServiceArea(area.id);
                          ref.invalidate(techOwnProfileProvider);
                        },
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Weekly Working Schedule',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontFamily: AppFontFamily.display,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            schedulesAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (err, _) => Text('Could not load schedule: $err'),
              data: (schedules) {
                const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
                final byDay = {for (final s in schedules) s.dayOfWeek: s};
                return Column(
                  children: List.generate(7, (day) {
                    final sched = byDay[day];
                    final isWorking = sched?.isWorking ?? true;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.borderSoft),
                      ),
                      child: SwitchListTile(
                        dense: true,
                        title: Text(
                          dayNames[day],
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(sched?.shortHours ?? '09:00–18:00'),
                        value: isWorking,
                        onChanged: (val) async {
                          await ref.read(technicianRepositoryProvider).saveSchedule(
                                dayOfWeek: day,
                                isWorking: val,
                                startTime: sched?.startTime ?? '09:00:00',
                                endTime: sched?.endTime ?? '18:00:00',
                              );
                          ref.invalidate(technicianSchedulesProvider);
                        },
                      ),
                    );
                  }),
                );
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Leave / Unavailable Periods',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontFamily: AppFontFamily.display,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showAddUnavailableSheet(context, ref),
                  icon: const Icon(Icons.event_busy_outlined, size: 18),
                  label: const Text('Add Leave'),
                ),
              ],
            ),
            unavailableAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const SizedBox.shrink(),
              data: (periods) {
                if (periods.isEmpty) {
                  return const Text(
                    'No scheduled leave or unavailable blocks.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  );
                }
                return Column(
                  children: periods
                      .map(
                        (p) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: AppColors.borderSoft),
                          ),
                          child: ListTile(
                            title: Text(
                              p.reason.isNotEmpty ? p.reason : 'Unavailable',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text('${p.startDatetime} → ${p.endDatetime}'),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: AppColors.error),
                              onPressed: () async {
                                await ref
                                    .read(technicianRepositoryProvider)
                                    .deleteUnavailablePeriod(p.id);
                                ref.invalidate(technicianUnavailablePeriodsProvider);
                              },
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
    );
  }

  Future<void> _showAddUnavailableSheet(BuildContext context, WidgetRef ref) async {
    final reasonCtrl = TextEditingController();
    int days = 1;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Add Unavailable / Leave Period',
                  style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.md),
              GharSewaTextField(controller: reasonCtrl, label: 'Reason (Optional)'),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                initialValue: days,
                decoration: const InputDecoration(labelText: 'Duration from now'),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('Next 24 hours')),
                  DropdownMenuItem(value: 2, child: Text('Next 2 days')),
                  DropdownMenuItem(value: 7, child: Text('Next 7 days')),
                ],
                onChanged: (v) => setSheetState(() => days = v ?? 1),
              ),
              const SizedBox(height: AppSpacing.md),
              GharSewaButton(
                label: 'Save Unavailable Block',
                onPressed: () async {
                  final now = DateTime.now();
                  await ref.read(technicianRepositoryProvider).createUnavailablePeriod(
                        startDatetime: now,
                        endDatetime: now.add(Duration(days: days)),
                        reason: reasonCtrl.text.trim(),
                      );
                  ref.invalidate(technicianUnavailablePeriodsProvider);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddAreaSheet(BuildContext context, WidgetRef ref) async {
    final cityCtrl = TextEditingController(text: 'Ghorahi');
    final districtCtrl = TextEditingController(text: 'Dang');
    final wardCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Add Service Area',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            GharSewaTextField(controller: cityCtrl, label: 'City / Municipality'),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(child: GharSewaTextField(controller: districtCtrl, label: 'District')),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: GharSewaTextField(
                    controller: wardCtrl,
                    label: 'Ward (Optional)',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            GharSewaButton(
              label: 'Save Area',
              onPressed: () async {
                try {
                  await ref.read(technicianRepositoryProvider).addServiceArea(
                        city: cityCtrl.text.trim(),
                        district: districtCtrl.text.trim(),
                        wardNumber: int.tryParse(wardCtrl.text.trim()),
                      );
                  ref.invalidate(techOwnProfileProvider);
                  if (ctx.mounted) Navigator.pop(ctx);
                } on ApiException catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(e.message)),
                    );
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceOfferFormSheet extends ConsumerStatefulWidget {
  const _ServiceOfferFormSheet({this.existing});

  final TechnicianServiceModel? existing;

  @override
  ConsumerState<_ServiceOfferFormSheet> createState() =>
      _ServiceOfferFormSheetState();
}

class _ServiceOfferFormSheetState extends ConsumerState<_ServiceOfferFormSheet> {
  String? _selectedServiceId;
  late final TextEditingController _minCtrl;
  late final TextEditingController _maxCtrl;
  late final TextEditingController _descCtrl;
  late final String _initialMin;
  late final String _initialMax;
  late final String _initialDesc;
  bool _saving = false;
  bool _allowPop = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _initialMin = widget.existing?.minPrice ?? '';
    _initialMax = widget.existing?.maxPrice ?? '';
    _initialDesc = widget.existing?.description ?? '';
    _selectedServiceId = widget.existing?.serviceId;
    _minCtrl = TextEditingController(text: _initialMin);
    _maxCtrl = TextEditingController(text: _initialMax);
    _descCtrl = TextEditingController(text: _initialDesc);
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges {
    return _minCtrl.text.trim() != _initialMin.trim() ||
        _maxCtrl.text.trim() != _initialMax.trim() ||
        _descCtrl.text.trim() != _initialDesc.trim();
  }

  Future<void> _attemptClose() async {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_hasUnsavedChanges) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
      return;
    }

    final discard = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Discard Changes?'),
        content: const SingleChildScrollView(
          child: Text(
            'You have unsaved changes in this service form. Discard them and close?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Keep Editing'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );

    if (discard == true && mounted) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!_isEdit && (_selectedServiceId == null || _selectedServiceId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a service option.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final repo = ref.read(technicianRepositoryProvider);
      if (_isEdit) {
        await repo.updateServiceOffering(
          widget.existing!.id,
          description: _descCtrl.text.trim(),
          minPrice: _minCtrl.text.trim(),
          maxPrice: _maxCtrl.text.trim(),
        );
      } else {
        await repo.addServiceOffering(
          serviceId: _selectedServiceId!,
          description: _descCtrl.text.trim(),
          minPrice: _minCtrl.text.trim(),
          maxPrice: _maxCtrl.text.trim(),
        );
      }
      ref.invalidate(techOwnProfileProvider);
      if (mounted) {
        setState(() => _allowPop = true);
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEdit ? 'Service offer updated!' : 'Service offer added!',
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = _isEdit
        ? const AsyncData<List<ServiceCatalogItemModel>>([])
        : ref.watch(activeServicesCatalogProvider);

    return PopScope(
      canPop: _allowPop || !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _attemptClose();
        }
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEdit ? 'Edit Service Offer' : 'Add Service Offering',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: _attemptClose,
                    icon: const Icon(Icons.close_rounded, color: AppColors.hearth),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (_isEdit) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderSoft),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        categoryIconFor(
                          widget.existing!.categorySlug,
                          widget.existing!.categoryName,
                        ),
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.existing!.serviceName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.hearth,
                              ),
                            ),
                            Text(
                              widget.existing!.categoryName,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ] else
                catalogAsync.when(
                  loading: () => ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 200),
                    child: const GharSewaLoadingView(message: 'Loading service catalog...'),
                  ),
                  error: (err, _) => AsyncStateView(
                    icon: Icons.wifi_off_rounded,
                    isError: true,
                    title: 'Could not load services',
                    message: err.toString(),
                    onRetry: () => ref.invalidate(activeServicesCatalogProvider),
                  ),
                  data: (catalog) {
                    if (catalog.isEmpty) {
                      return const AsyncStateView(
                        icon: Icons.handyman_outlined,
                        title: 'No services available',
                        message: 'No active services published yet.',
                      );
                    }
                    _selectedServiceId ??= catalog.first.id;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CHOOSE SERVICE OPTION',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                letterSpacing: 0.7,
                              ),
                        ),
                        const SizedBox(height: 10),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 240),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: catalog.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (_, idx) {
                              final item = catalog[idx];
                              final selected = _selectedServiceId == item.id;
                              return Material(
                                color: selected
                                    ? AppColors.primarySoft
                                    : AppColors.surfaceSoft,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(
                                    color: selected
                                        ? AppColors.primary
                                        : AppColors.borderSoft,
                                    width: selected ? 1.5 : 1,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () =>
                                      setState(() => _selectedServiceId = item.id),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: AppColors.surface,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            categoryIconFor('', item.categoryName),
                                            size: 19,
                                            color: selected
                                                ? AppColors.primary
                                                : AppColors.hearth,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14,
                                                  color: selected
                                                      ? AppColors.primary
                                                      : AppColors.hearth,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                item.description.isNotEmpty
                                                    ? '${item.categoryName} • ${item.description}'
                                                    : item.categoryName,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Icon(
                                          selected
                                              ? Icons.check_circle_rounded
                                              : Icons.radio_button_unchecked_rounded,
                                          color: selected
                                              ? AppColors.primary
                                              : AppColors.textSubtle,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: GharSewaTextField(
                      controller: _minCtrl,
                      label: 'Min Price (NPR)',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: GharSewaTextField(
                      controller: _maxCtrl,
                      label: 'Max Price (NPR)',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              GharSewaTextField(
                controller: _descCtrl,
                label: 'Notes (Optional)',
                maxLines: 2,
              ),
              const SizedBox(height: AppSpacing.lg),
              GharSewaButton(
                label: _isEdit ? 'Save Changes' : 'Add Service',
                isLoading: _saving,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
