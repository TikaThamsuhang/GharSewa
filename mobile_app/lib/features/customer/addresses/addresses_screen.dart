import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/gharsewa_text_field.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';

final customerAddressesProvider = FutureProvider.autoDispose<List<AddressModel>>((ref) {
  return ref.watch(customerRepositoryProvider).fetchAddresses();
});

class AddressesScreen extends ConsumerWidget {
  const AddressesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addressesAsync = ref.watch(customerAddressesProvider);

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: const GharSewaCircleBackButton(),
        title: const Text('Saved Addresses'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddAddressDialog(context, ref),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add Address'),
      ),
      body: addressesAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => AsyncStateView(
          icon: Icons.wifi_off_rounded,
          isError: true,
          title: 'Failed to load addresses',
          message: err.toString(),
          onRetry: () => ref.invalidate(customerAddressesProvider),
        ),
        data: (addresses) {
          if (addresses.isEmpty) {
            return AsyncStateView(
              icon: Icons.location_off_outlined,
              title: 'No saved addresses yet',
              message: 'Add your home or office address in Ghorahi so technicians know where to visit.',
              retryLabel: 'Add Address',
              onRetry: () => _showAddAddressDialog(context, ref),
            );
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => ref.refresh(customerAddressesProvider.future),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, 88),
              itemCount: addresses.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, idx) {
                final addr = addresses[idx];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primarySoft,
                      child: const Icon(Icons.home_outlined, color: AppColors.primary),
                    ),
                    title: Row(
                      children: [
                        Text(addr.label, style: Theme.of(context).textTheme.titleMedium),
                        if (addr.isDefault) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                            ),
                            child: const Text(
                              'Default',
                              style: TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Text(addr.fullLine),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: AppColors.error),
                      onPressed: () async {
                        try {
                          await ref.read(customerRepositoryProvider).deleteAddress(addr.id);
                          ref.invalidate(customerAddressesProvider);
                        } on ApiException catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                          }
                        }
                      },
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

  Future<void> _showAddAddressDialog(BuildContext context, WidgetRef ref) async {
    final formKey = GlobalKey<FormState>();
    final labelCtrl = TextEditingController(text: 'Home');
    final streetCtrl = TextEditingController();
    final wardCtrl = TextEditingController();
    final cityCtrl = TextEditingController(text: 'Ghorahi');
    final districtCtrl = TextEditingController(text: 'Dang');
    var isDefault = true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Add Service Address', style: Theme.of(ctx).textTheme.headlineSmall),
                  const SizedBox(height: AppSpacing.md),
                  GharSewaTextField(
                    controller: labelCtrl,
                    label: 'Label',
                    hintText: 'Home, Office, Rental',
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  GharSewaTextField(
                    controller: streetCtrl,
                    label: 'Tole / Street / Landmark',
                    hintText: 'e.g. Near Sahid Gate',
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: GharSewaTextField(
                          controller: cityCtrl,
                          label: 'City',
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: GharSewaTextField(
                          controller: wardCtrl,
                          label: 'Ward No.',
                          hintText: 'e.g. 15',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  GharSewaTextField(
                    controller: districtCtrl,
                    label: 'District',
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isDefault,
                    onChanged: (v) => setModalState(() => isDefault = v ?? true),
                    title: const Text('Set as default address'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  GharSewaButton(
                    label: 'Save Address',
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      try {
                        await ref.read(customerRepositoryProvider).createAddress(
                              label: labelCtrl.text.trim(),
                              streetAddress: streetCtrl.text.trim(),
                              wardNumber: int.tryParse(wardCtrl.text.trim()),
                              city: cityCtrl.text.trim(),
                              district: districtCtrl.text.trim(),
                              isDefault: isDefault,
                            );
                        ref.invalidate(customerAddressesProvider);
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
      ),
    );
  }
}
