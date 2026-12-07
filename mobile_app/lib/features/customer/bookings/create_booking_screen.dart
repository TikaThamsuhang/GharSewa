import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/gharsewa_text_field.dart';
import '../addresses/addresses_screen.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';
import '../technician_profiles/technician_profile_screen.dart';
import 'bookings_list_screen.dart';

class CreateBookingScreen extends ConsumerStatefulWidget {
  const CreateBookingScreen({
    super.key,
    required this.technicianId,
    this.initialTechnician,
  });

  final String technicianId;
  final PublicTechnicianModel? initialTechnician;

  @override
  ConsumerState<CreateBookingScreen> createState() =>
      _CreateBookingScreenState();
}

class _CreateBookingScreenState extends ConsumerState<CreateBookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descCtrl = TextEditingController();

  String? _selectedServiceId;
  String? _selectedAddressId;
  String _bookingType = 'QUOTE_REQUIRED';
  DateTime _preferredDatetime = DateTime.now().add(const Duration(hours: 3));
  int _selectedDayIndex = 0;
  int _selectedSlotIndex = 0;
  bool _submitting = false;
  String? _error;
  BookingModel? _createdBooking;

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
    _descCtrl.dispose();
    super.dispose();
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
                        setState(() => _selectedAddressId = a.id);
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

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'GS';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    if (_createdBooking != null) {
      return _BookingConfirmationView(
        booking: _createdBooking!,
        formattedSchedule: _formatDateLabel(_preferredDatetime),
        onBackHome: () => context.go('/customer'),
        onViewBooking: () => context.pushReplacement(
          '/customer/bookings/${_createdBooking!.id}',
        ),
      );
    }

    final techAsync = widget.initialTechnician != null
        ? AsyncValue.data(widget.initialTechnician!)
        : ref.watch(technicianDetailProvider(widget.technicianId));
    final addressesAsync = ref.watch(customerAddressesProvider);

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: const GharSewaCircleBackButton(),
        title: const Text('Book Service'),
      ),
      body: techAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => Center(child: Text(err.toString())),
        data: (tech) {
          _selectedServiceId ??= tech.services.firstOrNull?.serviceId;
          final activeSvc = tech.services
                  .where((s) => s.serviceId == _selectedServiceId)
                  .firstOrNull ??
              tech.services.firstOrNull;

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
                        // Top Service & Technician Summary Card (Making a Booking 1 style)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderSoft),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Text(
                                    _initials(tech.fullName),
                                    style: const TextStyle(
                                      fontFamily: AppFontFamily.display,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      color: AppColors.hearth,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                      activeSvc?.priceRangeLabel ?? 'Quote on request',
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
                            onChanged: (v) => setState(() => _selectedServiceId = v),
                          ),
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

                        // GHARSEWA Authoritative Booking Type Selection
                        Text(
                          'How should pricing work?',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Choose upfront quotation or on-site diagnosis.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: _WorkflowOptionCard(
                                title: 'Quote First',
                                subtitle: 'Itemized quote before repair',
                                icon: Icons.request_quote_outlined,
                                selected: _bookingType == 'QUOTE_REQUIRED',
                                onTap: () =>
                                    setState(() => _bookingType = 'QUOTE_REQUIRED'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _WorkflowOptionCard(
                                title: 'Inspect First',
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

                        // Select Date Strip (Making a Booking 1 horizontal day pills)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Select date',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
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
                          ],
                        ),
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
                                              'Save where ${tech.fullName} should visit in Ghorahi',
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
                              ],
                            );
                          },
                        ),

                        const SizedBox(height: AppSpacing.lg),

                        // Issue Notes
                        GharSewaTextField(
                          controller: _descCtrl,
                          label: 'Issue Note',
                          hintText:
                              'Anything the technician should know before arriving?',
                          maxLines: 3,
                          validator: (v) => (v == null || v.trim().length < 5)
                              ? 'Please describe the issue (at least 5 characters)'
                              : null,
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
                                          'Quote / Inspection',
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
                              const Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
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
                                  SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      'Cash after completion',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.end,
                                      style: TextStyle(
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
                            'You only pay after confirming the final quote or completed repair.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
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
                      onPressed: () => _submit(tech),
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
                      'Your request has been sent to ${booking.technicianName}. You will receive a notification once they accept and send a quote or schedule inspection.',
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
                          const SizedBox(height: 10),
                          _SummaryRow(
                            label: 'WORKFLOW',
                            value: booking.bookingType == 'QUOTE_REQUIRED'
                                ? 'Quote First'
                                : 'Inspection First',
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
