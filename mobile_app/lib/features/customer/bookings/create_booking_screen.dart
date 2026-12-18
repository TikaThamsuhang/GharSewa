import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/support_contact_launcher.dart';
import '../../../shared/widgets/booking_map_widget.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/gharsewa_text_field.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/urgency_badge.dart';
import '../addresses/addresses_screen.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';
import '../technician_profiles/technician_profile_screen.dart';
import 'bookings_list_screen.dart';

class CreateBookingScreen extends ConsumerStatefulWidget {
  const CreateBookingScreen({
    super.key,
    this.technicianId,
    this.initialTechnician,
    this.serviceId,
    this.initialService,
  }) : assert(technicianId != null || serviceId != null);

  final String? technicianId;
  final PublicTechnicianModel? initialTechnician;
  final String? serviceId;
  final ServiceItemModel? initialService;

  @override
  ConsumerState<CreateBookingScreen> createState() =>
      _CreateBookingScreenState();
}

class _CreateBookingScreenState extends ConsumerState<CreateBookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _problemNameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();

  String? _selectedServiceId;
  String? _selectedAddressId;
  String _bookingType = 'QUOTE_REQUIRED';
  String _urgency = 'NORMAL';
  bool _specifyPreferredTime = true;
  DateTime _preferredDatetime = DateTime.now().add(const Duration(hours: 3));
  int _selectedDayIndex = 0;
  int _selectedSlotIndex = 0;
  double? _pinLatitude;
  double? _pinLongitude;
  final List<({String name, Uint8List bytes})> _problemPhotos = [];
  bool _submitting = false;
  String? _error;
  BookingModel? _createdBooking;

  static const _urgencyOptions = [
    (
      value: 'LOW',
      label: 'Low',
      subtitle: 'Flexible timing, within a few days',
      color: AppColors.textSecondary,
    ),
    (
      value: 'NORMAL',
      label: 'Normal',
      subtitle: 'Standard response, 1–2 days',
      color: AppColors.primary,
    ),
    (
      value: 'HIGH',
      label: 'High',
      subtitle: 'Priority service, within 24 hours',
      color: AppColors.warning,
    ),
    (
      value: 'URGENT',
      label: 'Urgent',
      subtitle: 'Immediate assistance needed',
      color: AppColors.error,
    ),
  ];

  static const _timeSlots = [
    (label: '9 AM – 11 AM', hour: 9, minute: 30),
    (label: '12 PM – 2 PM', hour: 12, minute: 30),
    (label: '3 PM – 5 PM', hour: 15, minute: 30),
  ];

  @override
  void initState() {
    super.initState();
    _syncSlotFromDayAndSlot();
  }

  @override
  void dispose() {
    _problemNameCtrl.dispose();
    _descCtrl.dispose();
    _notesCtrl.dispose();
    _landmarkCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickProblemPhotos() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty || !mounted) return;
    final picked = <({String name, Uint8List bytes})>[];
    for (final file in files) {
      if (_problemPhotos.length + picked.length >= 6) break;
      final bytes = await file.xFile.readAsBytes();
      picked.add((name: file.name, bytes: bytes));
    }
    if (!mounted || picked.isEmpty) return;
    setState(() => _problemPhotos.addAll(picked));
  }

  void _syncSlotFromDayAndSlot() {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day)
        .add(Duration(days: _selectedDayIndex));
    final slot = _timeSlots[_selectedSlotIndex];
    var candidate = DateTime(day.year, day.month, day.day, slot.hour, slot.minute);
    if (!candidate.isAfter(now.add(const Duration(minutes: 30)))) {
      candidate = now.add(const Duration(hours: 2));
    }
    _preferredDatetime = candidate;
  }

  Future<void> _pickCustomDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _preferredDatetime.isBefore(now) ? now : _preferredDatetime,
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
      _preferredDatetime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _selectedDayIndex = -1;
    });
  }

  String _formatDateLabel(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day} ${months[dt.month - 1]} ${dt.year} • $h:$m $period';
  }

  void _showAddressPickerSheet(List<AddressModel> addresses) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Choose service location',
                  style: Theme.of(sheetCtx).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Select a saved Ghorahi address or add a new one.',
                  style: Theme.of(sheetCtx).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                ...addresses.map((a) {
                  final selected = a.id == _selectedAddressId;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        setState(() {
                          _selectedAddressId = a.id;
                          _pinLatitude = a.latitude ?? kGhorahiCenter.latitude;
                          _pinLongitude = a.longitude ?? kGhorahiCenter.longitude;
                        });
                        Navigator.of(sheetCtx).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: selected ? AppColors.primarySoft : AppColors.surfaceSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? AppColors.primary : AppColors.borderSoft,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 20,
                              color: selected ? AppColors.primary : AppColors.textSubtle,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    a.label.isNotEmpty ? a.label : 'Saved Address',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.hearth,
                                    ),
                                  ),
                                  Text(
                                    a.fullLine,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.textSecondary,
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
                }),
                const SizedBox(height: AppSpacing.sm),
                GharSewaButton(
                  label: 'Add or Manage Addresses',
                  variant: GharSewaButtonVariant.outlined,
                  icon: Icons.add_location_alt_outlined,
                  onPressed: () async {
                    Navigator.of(sheetCtx).pop();
                    await context.push('/customer/addresses');
                    ref.invalidate(customerAddressesProvider);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _submit({
    PublicTechnicianModel? tech,
    ServiceItemModel? managedService,
  }) async {
    if (!_formKey.currentState!.validate()) return;
    final serviceId =
        managedService?.id ??
        widget.serviceId ??
        _selectedServiceId ??
        tech?.services.firstOrNull?.serviceId;
    if (serviceId == null || _selectedAddressId == null) {
      setState(() => _error = 'Please select both a service and a saved address.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final repo = ref.read(customerRepositoryProvider);
      var booking = await repo.createBooking(
        technicianId: tech?.id,
        serviceId: serviceId,
        addressId: _selectedAddressId!,
        bookingType: _bookingType,
        problemName: _problemNameCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        customerNotes: _notesCtrl.text.trim(),
        locationLandmark: _landmarkCtrl.text.trim(),
        urgency: _urgency,
        preferredDatetime: _specifyPreferredTime ? _preferredDatetime : null,
        serviceLatitude: _pinLatitude,
        serviceLongitude: _pinLongitude,
      );

      for (final photo in _problemPhotos) {
        await repo.uploadCustomerProblemPhoto(
          booking.id,
          bytes: photo.bytes,
          fileName: photo.name,
        );
      }

      if (_problemPhotos.isNotEmpty) {
        booking = await repo.fetchBookingDetail(booking.id);
      }

      if (!mounted) return;
      ref.invalidate(customerBookingsProvider);
      setState(() {
        _submitting = false;
        _createdBooking = booking;
      });
    } on ApiException catch (e) {
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_createdBooking != null) {
      return _BookingConfirmationView(
        booking: _createdBooking!,
        formattedSchedule: _specifyPreferredTime
            ? _formatDateLabel(_preferredDatetime)
            : 'Not specified',
        onBackHome: () => context.go('/customer'),
        onViewBooking: () => context.pushReplacement(
          '/customer/bookings/${_createdBooking!.id}',
        ),
      );
    }

    final isManagedMode = widget.serviceId != null && widget.technicianId == null;
    final addressesAsync = ref.watch(customerAddressesProvider);

    if (isManagedMode) {
      final availAsync = ref.watch(serviceAvailabilityProvider(widget.serviceId!));
      final config = ref.watch(platformConfigProvider).value ??
          const PlatformConfigModel();
      final svc = widget.initialService;
      return Scaffold(
        appBar: AppBar(
          leadingWidth: 56,
          leading: const GharSewaCircleBackButton(),
          title: Text(svc?.name ?? 'Request Service'),
        ),
        body: _buildBookingFormBody(
          context,
          tech: null,
          managedService: svc,
          managedAvailability: availAsync,
          supportPhone: config.supportPhone,
          supportWhatsapp: config.supportWhatsapp,
          addressesAsync: addressesAsync,
        ),
      );
    }

    final techAsync = widget.initialTechnician != null
        ? AsyncValue.data(widget.initialTechnician!)
        : ref.watch(technicianDetailProvider(widget.technicianId!));

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: const GharSewaCircleBackButton(),
        title: const Text('Book Service'),
      ),
      body: techAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => Center(child: Text(err.toString())),
        data: (tech) => _buildBookingFormBody(
          context,
          tech: tech,
          managedService: null,
          managedAvailability: null,
          supportPhone: '',
          supportWhatsapp: '',
          addressesAsync: addressesAsync,
        ),
      ),
    );
  }

  Widget _buildBookingFormBody(
    BuildContext context, {
    required PublicTechnicianModel? tech,
    required ServiceItemModel? managedService,
    required AsyncValue<ServiceAvailabilityModel>? managedAvailability,
    required String supportPhone,
    required String supportWhatsapp,
    required AsyncValue<List<AddressModel>> addressesAsync,
  }) {
    if (tech != null) {
      _selectedServiceId ??= tech.services.firstOrNull?.serviceId;
    } else if (widget.serviceId != null) {
      _selectedServiceId ??= widget.serviceId;
    }
    final activeSvc = tech == null
        ? null
        : (tech.services.where((s) => s.serviceId == _selectedServiceId).firstOrNull ??
            tech.services.firstOrNull);

    return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Service Summary Card (Managed vs Direct)
                        if (tech == null) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.borderSoft),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: AppColors.primarySoft,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.verified_user_outlined,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            managedService?.name ??
                                                managedAvailability?.value
                                                    ?.serviceName ??
                                                'GHARSEWA Managed Service',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.hearth,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            managedService?.categoryName ??
                                                'Assigned & coordinated by GHARSEWA Support',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (managedAvailability?.value != null) ...[
                                      const SizedBox(width: 8),
                                      AppStatusBadge(
                                        status: managedAvailability!
                                            .value!
                                            .availabilityStatus,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'GHARSEWA Support selects a verified specialist, coordinates price estimates, and stays in touch ($supportPhone).',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const SizedBox(height: 8),
                                TextButton.icon(
                                  onPressed: () =>
                                      SupportContactLauncher.openWhatsApp(
                                    whatsappNumber: supportWhatsapp,
                                    message:
                                        'Namaste GHARSEWA Support, I would like to enquire about ${managedService?.name ?? 'this service'}.',
                                  ),
                                  icon: const Icon(Icons.chat_outlined, size: 16),
                                  label: const Text('Enquire on WhatsApp'),
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    foregroundColor: AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.borderSoft),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 52,
                                  height: 52,
                                  child: RectangularProfilePhoto(
                                    name: tech.fullName,
                                    photoUrl: tech.profilePhoto,
                                    borderRadius: 12,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        activeSvc?.serviceName ?? 'Home Service',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.hearth,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          if (tech.isVerified) ...[
                                            const Icon(
                                              Icons.verified_rounded,
                                              size: 13.5,
                                              color: AppColors.success,
                                            ),
                                            const SizedBox(width: 4),
                                          ],
                                          Flexible(
                                            child: Text(
                                              tech.fullName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        activeSvc?.priceRangeLabel ??
                                            'Price estimate on request',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.accent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (tech.services.length > 1) ...[
                            const SizedBox(height: AppSpacing.md),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedServiceId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Service requested',
                              ),
                              items: tech.services
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s.serviceId,
                                      child: Text(
                                        '${s.serviceName} (${s.priceRangeLabel})',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedServiceId = v),
                            ),
                          ],
                        ],

                        if (_error != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.errorSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                color: AppColors.error,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: AppSpacing.lg),

                        // Problem Name (required)
                        GharSewaTextField(
                          controller: _problemNameCtrl,
                          label: 'Problem Name *',
                          hintText: 'e.g., Leaking kitchen pipe, MCB tripping',
                          validator: (v) => (v == null || v.trim().length < 3)
                              ? 'Please enter a short problem name'
                              : null,
                        ),

                        const SizedBox(height: AppSpacing.lg),

                        // GHARSEWA Booking Type Selection
                        Text(
                          'Booking Type',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Choose Price Estimate Required or Inspection First.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: _WorkflowOptionCard(
                                title: 'Price Estimate Required',
                                subtitle: 'Itemised price estimate before repair',
                                icon: Icons.request_quote_outlined,
                                selected: _bookingType == 'QUOTE_REQUIRED',
                                onTap: () =>
                                    setState(() => _bookingType = 'QUOTE_REQUIRED'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _WorkflowOptionCard(
                                title: 'Inspection First',
                                subtitle: 'Diagnose on-site, agree later',
                                icon: Icons.search_rounded,
                                selected: _bookingType == 'INSPECTION_FIRST',
                                onTap: () =>
                                    setState(() => _bookingType = 'INSPECTION_FIRST'),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: AppSpacing.lg),

                        // Urgency selector
                        Text(
                          'Urgency',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Select how quickly this service is needed.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 2.35,
                          children: _urgencyOptions.map((opt) {
                            final selected = _urgency == opt.value;
                            return InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => setState(() => _urgency = opt.value),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.primarySoft
                                      : AppColors.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.primary
                                        : AppColors.borderSoft,
                                    width: selected ? 1.5 : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      opt.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? AppColors.primary
                                            : opt.color,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      opt.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),

                        const SizedBox(height: AppSpacing.lg),

                        // Preferred Date & Time (Optional)
                        Text(
                          'Preferred date & time (Optional)',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            if (_specifyPreferredTime)
                              TextButton(
                                onPressed: _pickCustomDateTime,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text('Custom time'),
                              ),
                            TextButton(
                              onPressed: () => setState(
                                () => _specifyPreferredTime = !_specifyPreferredTime,
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                _specifyPreferredTime ? 'Not specified' : 'Pick time',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Preferred date and time help the technician plan, and are not a confirmed appointment until accepted.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSubtle,
                          ),
                        ),
                        if (_specifyPreferredTime) ...[
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          height: 62,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: 7,
                            separatorBuilder: (_, _) => const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final now = DateTime.now();
                              final day = DateTime(now.year, now.month, now.day)
                                  .add(Duration(days: idx));
                              const weekdays = [
                                'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN',
                              ];
                              final selected = _selectedDayIndex == idx;
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => setState(() {
                                  _selectedDayIndex = idx;
                                  _syncSlotFromDayAndSlot();
                                }),
                                child: Container(
                                  width: 52,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.hearth
                                        : AppColors.surfaceSoft,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        weekdays[day.weekday - 1],
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: selected
                                              ? Colors.white70
                                              : AppColors.textSubtle,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        day.day.toString().padLeft(2, '0'),
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: selected
                                              ? Colors.white
                                              : AppColors.hearth,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        Text(
                          'Preferred time window',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: List.generate(_timeSlots.length, (idx) {
                            final selected = _selectedDayIndex >= 0 &&
                                _selectedSlotIndex == idx;
                            return ChoiceChip(
                              label: Text(_timeSlots[idx].label),
                              selected: selected,
                              selectedColor: AppColors.hearth,
                              backgroundColor: AppColors.surfaceSoft,
                              side: BorderSide.none,
                              labelStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: selected ? Colors.white : AppColors.hearth,
                              ),
                              onSelected: (_) => setState(() {
                                if (_selectedDayIndex < 0) _selectedDayIndex = 0;
                                _selectedSlotIndex = idx;
                                _syncSlotFromDayAndSlot();
                              }),
                            );
                          }),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Selected: ${_formatDateLabel(_preferredDatetime)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        ] else ...[
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSoft,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.borderSoft),
                            ),
                            child: const Text(
                              'Preferred schedule: Not specified (Flexible)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: AppSpacing.lg),

                        // Service Location (Adding an Address.jpg card)
                        addressesAsync.when(
                          loading: () => const LinearProgressIndicator(),
                          error: (err, _) => Text('Failed to load addresses: $err'),
                          data: (addresses) {
                            if (addresses.isEmpty) {
                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () async {
                                  await context.push('/customer/addresses');
                                  ref.invalidate(customerAddressesProvider);
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.borderSoft),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: AppColors.accentSoft,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: const Icon(
                                          Icons.location_on_outlined,
                                          color: AppColors.accent,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Add a service address',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.hearth,
                                              ),
                                            ),
                                            Text(
                                              tech != null
                                                  ? 'Save where ${tech.fullName} should visit in Ghorahi'
                                                  : 'Save where service is needed in Ghorahi',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: AppColors.textSubtle,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            _selectedAddressId ??= addresses
                                    .where((a) => a.isDefault)
                                    .firstOrNull
                                    ?.id ??
                                addresses.first.id;
                            final selectedAddr = addresses
                                    .where((a) => a.id == _selectedAddressId)
                                    .firstOrNull ??
                                addresses.first;

                            _pinLatitude ??=
                                selectedAddr.latitude ?? kGhorahiCenter.latitude;
                            _pinLongitude ??=
                                selectedAddr.longitude ?? kGhorahiCenter.longitude;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Service location',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          _showAddressPickerSheet(addresses),
                                      child: const Text('Change'),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.primary,
                                      width: 1.4,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: AppColors.primarySoft,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: const Icon(
                                          Icons.location_on_outlined,
                                          color: AppColors.primary,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.accentSoft,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                (selectedAddr.label.isNotEmpty
                                                        ? selectedAddr.label
                                                        : 'SAVED')
                                                    .toUpperCase(),
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.accent,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 5),
                                            Text(
                                              selectedAddr.fullLine,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.hearth,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  'Pin exact service location on map',
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Tap anywhere on the map to adjust the service pin (static location selection only).',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textSubtle,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                BookingMapWidget(
                                  latitude: _pinLatitude ?? kGhorahiCenter.latitude,
                                  longitude: _pinLongitude ?? kGhorahiCenter.longitude,
                                  interactive: true,
                                  height: 190,
                                  onLocationSelected: (lat, lng) => setState(() {
                                    _pinLatitude = lat;
                                    _pinLongitude = lng;
                                  }),
                                ),
                                if (_pinLatitude != null && _pinLongitude != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Pin: ${_pinLatitude!.toStringAsFixed(5)}, ${_pinLongitude!.toStringAsFixed(5)}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),

                        const SizedBox(height: AppSpacing.lg),

                        // Problem Description & Customer Important Notes
                        GharSewaTextField(
                          controller: _descCtrl,
                          label: 'Problem Description *',
                          hintText:
                              'Describe the problem, symptoms, or what needs repair...',
                          maxLines: 3,
                          validator: (v) => (v == null || v.trim().length < 5)
                              ? 'Please describe the problem (at least 5 characters)'
                              : null,
                        ),

                        const SizedBox(height: AppSpacing.md),

                        GharSewaTextField(
                          controller: _landmarkCtrl,
                          label: 'Landmark or Directions (Optional)',
                          hintText: 'e.g., Near Tulsipur Chowk, yellow gate on left',
                        ),

                        const SizedBox(height: AppSpacing.md),

                        GharSewaTextField(
                          controller: _notesCtrl,
                          label: 'Customer Important Notes (Optional)',
                          hintText:
                              'Access instructions, gate info, landmark, safety notes...',
                          maxLines: 2,
                        ),

                        const SizedBox(height: AppSpacing.lg),

                        // Add Photos of the Problem
                        Text(
                          'Add Photos of the Problem',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Optional photos help the technician diagnose the issue accurately before arriving.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (_problemPhotos.isNotEmpty) ...[
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (int i = 0; i < _problemPhotos.length; i++)
                                Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.memory(
                                        _problemPhotos[i].bytes,
                                        width: 82,
                                        height: 82,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    Positioned(
                                      top: 2,
                                      right: 2,
                                      child: GestureDetector(
                                        onTap: () => setState(
                                          () => _problemPhotos.removeAt(i),
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: const BoxDecoration(
                                            color: Colors.black54,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.close_rounded,
                                            color: Colors.white,
                                            size: 14,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        GharSewaButton(
                          label: _problemPhotos.isEmpty
                              ? 'Add Photos of the Problem'
                              : 'Add More Photos (${_problemPhotos.length}/6)',
                          variant: GharSewaButtonVariant.outlined,
                          icon: Icons.add_photo_alternate_outlined,
                          onPressed: _problemPhotos.length >= 6 ? null : _pickProblemPhotos,
                        ),

                        const SizedBox(height: AppSpacing.lg),

                        // Honest Payment & Rate Ledger (Making a Booking 2 style, no promo/precharge)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Indicative estimate',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      activeSvc?.priceRangeLabel ??
                                          'Price Estimate / Inspection',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.end,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.hearth,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Payment',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      tech != null
                                          ? 'Cash after completion'
                                          : 'Online payment after review',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.end,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Text(
                            'You only pay online after approving the price estimate and completed work.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        if (supportPhone.isNotEmpty || supportWhatsapp.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Center(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 4,
                              children: [
                                Text(
                                  'Need help?',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                TextButton.icon(
                                  onPressed: () =>
                                      SupportContactLauncher.openWhatsApp(
                                    whatsappNumber: supportWhatsapp,
                                    message:
                                        'Namaste GHARSEWA Support, I need help filling the booking form for ${managedService?.name ?? 'a service'}.',
                                  ),
                                  icon: const Icon(Icons.chat_outlined, size: 14),
                                  label: const Text('WhatsApp Support'),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    foregroundColor: AppColors.success,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () => SupportContactLauncher.callPhone(
                                    phoneNumber: supportPhone,
                                  ),
                                  icon: const Icon(Icons.call_outlined, size: 14),
                                  label: const Text('Call'),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // Sticky Bottom CTA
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
                      label: 'Submit Booking Request',
                      isLoading: _submitting,
                      onPressed: () => _submit(
                        tech: tech,
                        managedService: managedService,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
  }
}

class _WorkflowOptionCard extends StatelessWidget {
  const _WorkflowOptionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderSoft,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.hearth,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Calm confirmation view inspired by Sajilo Sewa's Booking Confirmation.jpg.
class _BookingConfirmationView extends StatelessWidget {
  const _BookingConfirmationView({
    required this.booking,
    required this.formattedSchedule,
    required this.onBackHome,
    required this.onViewBooking,
  });

  final BookingModel booking;
  final String formattedSchedule;
  final VoidCallback onBackHome;
  final VoidCallback onViewBooking;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  onPressed: onBackHome,
                  icon: const Icon(Icons.close_rounded, color: AppColors.hearth),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Column(
                  children: [
                    const SizedBox(height: AppSpacing.xl),
                    Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        color: AppColors.successSoft,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.25),
                          width: 6,
                        ),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: AppColors.success,
                        size: 40,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Booking request sent!',
                      style: Theme.of(context).textTheme.headlineMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      booking.isManaged
                          ? 'Your service request has been received. GHARSEWA Support will contact you shortly.'
                          : 'Your request has been sent to ${booking.technicianName}. You will receive a notification once they accept and send a price estimate or schedule inspection.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderSoft),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SummaryRow(
                            label: 'SERVICE',
                            value: booking.serviceName,
                          ),
                          if (booking.problemName.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _SummaryRow(
                              label: 'PROBLEM',
                              value: booking.problemName,
                            ),
                          ],
                          const SizedBox(height: 10),
                          _SummaryRow(
                            label: 'BOOKING TYPE',
                            value: booking.bookingTypeLabel,
                          ),
                          const SizedBox(height: 10),
                          _SummaryRow(
                            label: 'URGENCY',
                            value: urgencyLabel(booking.urgency),
                          ),
                          const SizedBox(height: 10),
                          _SummaryRow(
                            label: 'PREFERRED TIME',
                            value: formattedSchedule,
                          ),
                          const SizedBox(height: 10),
                          _SummaryRow(
                            label: 'STATUS',
                            value: booking.status,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: GharSewaButton(
                      label: 'Back to home',
                      variant: GharSewaButtonVariant.outlined,
                      onPressed: onBackHome,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GharSewaButton(
                      label: 'View booking',
                      onPressed: onViewBooking,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                letterSpacing: 0.6,
              ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.hearth,
            ),
          ),
        ),
      ],
    );
  }
}
