import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/booking_map_widget.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/gharsewa_text_field.dart';
import '../../customer/models/customer_models.dart';
import '../../customer/service_search/technician_search_screen.dart';
import '../data/support_admin_repository.dart';

class SupportCreateBookingScreen extends ConsumerStatefulWidget {
  const SupportCreateBookingScreen({super.key});

  @override
  ConsumerState<SupportCreateBookingScreen> createState() =>
      _SupportCreateBookingScreenState();
}

class _SupportCreateBookingScreenState
    extends ConsumerState<SupportCreateBookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneCtrl = TextEditingController();
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _problemCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _cityCtrl = TextEditingController(text: 'Ghorahi');
  final _districtCtrl = TextEditingController(text: 'Dang');
  final _wardCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();

  String? _serviceId;
  String _sourceChannel = 'PHONE';
  String _bookingType = 'QUOTE_REQUIRED';
  String _urgency = 'NORMAL';
  double _lat = kGhorahiCenter.latitude;
  double _lng = kGhorahiCenter.longitude;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _problemCtrl.dispose();
    _descCtrl.dispose();
    _notesCtrl.dispose();
    _streetCtrl.dispose();
    _cityCtrl.dispose();
    _districtCtrl.dispose();
    _wardCtrl.dispose();
    _landmarkCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _serviceId == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final created = await ref.read(supportAdminRepositoryProvider).supportCreateBooking(
            customerPhone: _phoneCtrl.text,
            customerFirstName: _firstNameCtrl.text,
            customerLastName: _lastNameCtrl.text,
            serviceId: _serviceId!,
            bookingType: _bookingType,
            sourceChannel: _sourceChannel,
            problemName: _problemCtrl.text,
            description: _descCtrl.text,
            customerNotes: _notesCtrl.text,
            urgency: _urgency,
            streetAddress: _streetCtrl.text,
            city: _cityCtrl.text,
            district: _districtCtrl.text,
            wardNumber: int.tryParse(_wardCtrl.text.trim()),
            locationLandmark: _landmarkCtrl.text,
            serviceLatitude: _lat,
            serviceLongitude: _lng,
          );
      if (!mounted) return;
      context.pushReplacement('/support/bookings/${created.id}');
    } on ApiException catch (e) {
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final servicesAsync = ref.watch(
      searchServicesProvider(const ServiceSearchParams()),
    );

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: const GharSewaCircleBackButton(),
        title: const Text('New Phone / WhatsApp Booking'),
      ),
      body: servicesAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => Center(child: Text(err.toString())),
        data: (List<ServiceItemModel> services) {
          _serviceId ??= services.firstOrNull?.id;
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.errorSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(_error!, style: const TextStyle(color: AppColors.error)),
                  ),
                DropdownButtonFormField<String>(
                  initialValue: _sourceChannel,
                  decoration: const InputDecoration(labelText: 'Request Channel'),
                  items: const [
                    DropdownMenuItem(value: 'PHONE', child: Text('Phone Call')),
                    DropdownMenuItem(value: 'WHATSAPP', child: Text('WhatsApp Business')),
                  ],
                  onChanged: (v) => setState(() => _sourceChannel = v ?? 'PHONE'),
                ),
                const SizedBox(height: AppSpacing.md),
                GharSewaTextField(
                  controller: _phoneCtrl,
                  label: 'Customer Phone *',
                  hintText: '98XXXXXXXX',
                  keyboardType: TextInputType.phone,
                  validator: (v) => (v == null || v.trim().length < 10)
                      ? 'Valid Nepal phone required'
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: GharSewaTextField(
                        controller: _firstNameCtrl,
                        label: 'First Name *',
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GharSewaTextField(
                        controller: _lastNameCtrl,
                        label: 'Last Name',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: _serviceId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Service *'),
                  items: services
                      .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                      .toList(),
                  onChanged: (v) => setState(() => _serviceId = v),
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: _bookingType,
                  decoration: const InputDecoration(labelText: 'Booking Type'),
                  items: const [
                    DropdownMenuItem(
                        value: 'QUOTE_REQUIRED', child: Text('Price Estimate Required')),
                    DropdownMenuItem(
                        value: 'INSPECTION_FIRST', child: Text('Inspection First')),
                  ],
                  onChanged: (v) => setState(() => _bookingType = v ?? 'QUOTE_REQUIRED'),
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: _urgency,
                  decoration: const InputDecoration(labelText: 'Urgency'),
                  items: const [
                    DropdownMenuItem(value: 'LOW', child: Text('Low')),
                    DropdownMenuItem(value: 'NORMAL', child: Text('Normal')),
                    DropdownMenuItem(value: 'HIGH', child: Text('High')),
                    DropdownMenuItem(value: 'URGENT', child: Text('Urgent')),
                  ],
                  onChanged: (v) => setState(() => _urgency = v ?? 'NORMAL'),
                ),
                const SizedBox(height: AppSpacing.sm),
                GharSewaTextField(
                  controller: _problemCtrl,
                  label: 'Problem Name *',
                  validator: (v) =>
                      (v == null || v.trim().length < 3) ? 'Required' : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                GharSewaTextField(
                  controller: _descCtrl,
                  label: 'Problem Description',
                  maxLines: 3,
                ),
                const SizedBox(height: AppSpacing.sm),
                GharSewaTextField(
                  controller: _streetCtrl,
                  label: 'Street / Tole Address *',
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(child: GharSewaTextField(controller: _cityCtrl, label: 'City')),
                    const SizedBox(width: 8),
                    Expanded(
                        child: GharSewaTextField(controller: _districtCtrl, label: 'District')),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 80,
                      child: GharSewaTextField(
                        controller: _wardCtrl,
                        label: 'Ward',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                GharSewaTextField(
                  controller: _landmarkCtrl,
                  label: 'Landmark / Directions',
                ),
                const SizedBox(height: AppSpacing.sm),
                GharSewaTextField(
                  controller: _notesCtrl,
                  label: 'Important Notes',
                  maxLines: 2,
                ),
                const SizedBox(height: AppSpacing.md),
                BookingMapWidget(
                  latitude: _lat,
                  longitude: _lng,
                  interactive: true,
                  height: 170,
                  onLocationSelected: (lat, lng) => setState(() {
                    _lat = lat;
                    _lng = lng;
                  }),
                ),
                const SizedBox(height: AppSpacing.lg),
                GharSewaButton(
                  label: 'Create Managed Booking',
                  isLoading: _submitting,
                  onPressed: _submit,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
