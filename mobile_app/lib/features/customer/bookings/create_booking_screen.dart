import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_text_field.dart';
import '../addresses/addresses_screen.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';
import '../technician_profiles/technician_profile_screen.dart';

class CreateBookingScreen extends ConsumerStatefulWidget {
  const CreateBookingScreen({
    super.key,
    required this.technicianId,
    this.initialTechnician,
  });

  final String technicianId;
  final PublicTechnicianModel? initialTechnician;

  @override
  ConsumerState<CreateBookingScreen> createState() => _CreateBookingScreenState();
}

class _CreateBookingScreenState extends ConsumerState<CreateBookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descCtrl = TextEditingController();

  String? _selectedServiceId;
  String? _selectedAddressId;
  String _bookingType = 'QUOTE_REQUIRED';
  DateTime _preferredDatetime = DateTime.now().add(const Duration(hours: 4));
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _preferredDatetime,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_preferredDatetime),
    );
    if (time == null || !mounted) return;
    setState(() {
      _preferredDatetime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _submit(PublicTechnicianModel tech) async {
    if (!_formKey.currentState!.validate()) return;
    final serviceId = _selectedServiceId ?? tech.services.firstOrNull?.serviceId;
    if (serviceId == null || _selectedAddressId == null) {
      setState(() => _error = 'Please select both a service and a saved address.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final booking = await ref.read(customerRepositoryProvider).createBooking(
            technicianId: tech.id,
            serviceId: serviceId,
            addressId: _selectedAddressId!,
            bookingType: _bookingType,
            description: _descCtrl.text.trim(),
            preferredDatetime: _preferredDatetime,
          );
      if (!mounted) return;
      context.pushReplacement('/customer/bookings/${booking.id}');
    } on ApiException catch (e) {
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final techAsync = widget.initialTechnician != null
        ? AsyncValue.data(widget.initialTechnician!)
        : ref.watch(technicianDetailProvider(widget.technicianId));
    final addressesAsync = ref.watch(customerAddressesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Request Service')),
      body: techAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text(err.toString())),
        data: (tech) {
          _selectedServiceId ??= tech.services.firstOrNull?.serviceId;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Technician: ${tech.fullName}', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.lg),
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.errorSoft,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      ),
                      child: Text(_error!, style: const TextStyle(color: AppColors.error)),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  DropdownButtonFormField<String>(
                    initialValue: _selectedServiceId,
                    decoration: const InputDecoration(labelText: 'Select Service'),
                    items: tech.services
                        .map(
                          (s) => DropdownMenuItem(
                            value: s.serviceId,
                            child: Text('${s.serviceName} (${s.priceRangeLabel})'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _selectedServiceId = v),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Booking Workflow', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'QUOTE_REQUIRED',
                        label: Text('Quote First'),
                        icon: Icon(Icons.request_quote_outlined),
                      ),
                      ButtonSegment(
                        value: 'INSPECTION_FIRST',
                        label: Text('Inspect First'),
                        icon: Icon(Icons.search_rounded),
                      ),
                    ],
                    selected: {_bookingType},
                    onSelectionChanged: (s) => setState(() => _bookingType = s.first),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _bookingType == 'QUOTE_REQUIRED'
                        ? 'Technician sends an itemized quotation for your approval before work starts.'
                        : 'Technician visits to inspect first, then proposes a direct price or formal quote.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Service Address', style: Theme.of(context).textTheme.titleMedium),
                      TextButton.icon(
                        onPressed: () async {
                          await context.push('/customer/addresses');
                          ref.invalidate(customerAddressesProvider);
                        },
                        icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                        label: const Text('Manage'),
                      ),
                    ],
                  ),
                  addressesAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (err, _) => Text('Failed to load addresses: $err'),
                    data: (addresses) {
                      if (addresses.isEmpty) {
                        return Card(
                          child: ListTile(
                            title: const Text('No saved addresses'),
                            subtitle: const Text('Tap Manage to add your Ghorahi address.'),
                            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                            onTap: () async {
                              await context.push('/customer/addresses');
                              ref.invalidate(customerAddressesProvider);
                            },
                          ),
                        );
                      }
                      _selectedAddressId ??= addresses
                              .where((a) => a.isDefault)
                              .firstOrNull
                              ?.id ??
                          addresses.first.id;

                      return DropdownButtonFormField<String>(
                        initialValue: _selectedAddressId,
                        decoration: const InputDecoration(labelText: 'Choose Address'),
                        items: addresses
                            .map(
                              (a) => DropdownMenuItem(
                                value: a.id,
                                child: Text('${a.label} — ${a.fullLine}', overflow: TextOverflow.ellipsis),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _selectedAddressId = v),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.schedule_rounded, color: AppColors.primary),
                      title: const Text('Preferred Date & Time'),
                      subtitle: Text(
                        '${_preferredDatetime.year}-${_preferredDatetime.month.toString().padLeft(2, '0')}-${_preferredDatetime.day.toString().padLeft(2, '0')} '
                        '${_preferredDatetime.hour.toString().padLeft(2, '0')}:${_preferredDatetime.minute.toString().padLeft(2, '0')}',
                      ),
                      trailing: const Text('Change', style: TextStyle(color: AppColors.primary)),
                      onTap: _pickDateTime,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  GharSewaTextField(
                    controller: _descCtrl,
                    label: 'Problem Description',
                    hintText: 'Describe the issue clearly (e.g. kitchen sink pipe leaking under basin)...',
                    maxLines: 4,
                    validator: (v) => (v == null || v.trim().length < 5)
                        ? 'Please describe the service needed'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  GharSewaButton(
                    label: 'Submit Booking Request',
                    isLoading: _submitting,
                    onPressed: () => _submit(tech),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
