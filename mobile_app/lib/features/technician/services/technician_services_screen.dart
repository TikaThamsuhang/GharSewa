import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_text_field.dart';
import '../data/technician_repository.dart';
import '../models/technician_models.dart';
import '../profile/technician_verification_screen.dart';

final activeServicesCatalogProvider = FutureProvider<List<ServiceCatalogItemModel>>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchAllActiveServices();
});

class TechnicianServicesAndAreasTab extends ConsumerWidget {
  const TechnicianServicesAndAreasTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(techOwnProfileProvider);

    return profileAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => AsyncStateView(
        icon: Icons.wifi_off_rounded,
        isError: true,
        title: 'Failed to load services',
        message: err.toString(),
        onRetry: () => ref.invalidate(techOwnProfileProvider),
      ),
      data: (profile) => RefreshIndicator(
        onRefresh: () => ref.refresh(techOwnProfileProvider.future),
        child: ListView(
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
                  onPressed: () => _showAddServiceSheet(context, ref),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Service'),
                ),
              ],
            ),
            const SizedBox(height: 6),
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
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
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
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.home_repair_service_outlined,
                          color: AppColors.primary,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        svc.serviceName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('${svc.categoryName} • ${svc.priceRangeLabel}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: AppColors.error),
                        onPressed: () async {
                          await ref.read(technicianRepositoryProvider).deleteServiceOffering(svc.id);
                          ref.invalidate(techOwnProfileProvider);
                        },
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
            const SizedBox(height: 6),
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
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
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
          ],
        ),
      ),
    );
  }

  Future<void> _showAddServiceSheet(BuildContext context, WidgetRef ref) async {
    final catalog = await ref.read(activeServicesCatalogProvider.future);
    if (!context.mounted || catalog.isEmpty) return;

    String selectedId = catalog.first.id;
    final descCtrl = TextEditingController();
    final minCtrl = TextEditingController();
    final maxCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Add Service Offering', style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: selectedId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Service'),
                  items: catalog
                      .map((s) => DropdownMenuItem(value: s.id, child: Text('${s.categoryName}: ${s.name}')))
                      .toList(),
                  onChanged: (v) => setModalState(() => selectedId = v ?? selectedId),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: GharSewaTextField(
                        controller: minCtrl,
                        label: 'Min Price (NPR)',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: GharSewaTextField(
                        controller: maxCtrl,
                        label: 'Max Price (NPR)',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                GharSewaTextField(
                  controller: descCtrl,
                  label: 'Notes (Optional)',
                  maxLines: 2,
                ),
                const SizedBox(height: AppSpacing.lg),
                GharSewaButton(
                  label: 'Add Service',
                  onPressed: () async {
                    try {
                      await ref.read(technicianRepositoryProvider).addServiceOffering(
                            serviceId: selectedId,
                            description: descCtrl.text.trim(),
                            minPrice: minCtrl.text.trim(),
                            maxPrice: maxCtrl.text.trim(),
                          );
                      ref.invalidate(techOwnProfileProvider);
                      if (ctx.mounted) Navigator.pop(ctx);
                    } on ApiException catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    }
                  },
                ),
              ],
            ),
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
            Text('Add Service Area', style: Theme.of(ctx).textTheme.headlineSmall),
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
                    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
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
