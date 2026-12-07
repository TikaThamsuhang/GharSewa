import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/booking_map_widget.dart';
import '../../../shared/widgets/booking_photos_section.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/urgency_badge.dart';
import '../../customer/bookings/booking_detail_screen.dart';
import '../../customer/data/customer_repository.dart';
import '../../customer/models/customer_models.dart';
import '../data/technician_repository.dart';

class TechnicianBookingDetailScreen extends ConsumerStatefulWidget {
  const TechnicianBookingDetailScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<TechnicianBookingDetailScreen> createState() =>
      _TechnicianBookingDetailScreenState();
}

class _TechnicianBookingDetailScreenState extends ConsumerState<TechnicianBookingDetailScreen> {
  bool _busy = false;

  Future<void> _refreshAll() async {
    ref.invalidate(bookingDetailProvider(widget.bookingId));
    ref.invalidate(bookingQuotationsProvider(widget.bookingId));
    ref.invalidate(bookingHistoryProvider(widget.bookingId));
    try {
      await Future.wait([
        ref.read(bookingDetailProvider(widget.bookingId).future),
        ref.read(bookingQuotationsProvider(widget.bookingId).future),
        ref.read(bookingHistoryProvider(widget.bookingId).future),
      ]);
    } catch (_) {}
  }

  Future<void> _runAction(Future<void> Function() fn, String message) async {
    setState(() => _busy = true);
    try {
      await fn();
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _promptText(String title, String label) async {
    final ctrl = TextEditingController();
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                    fontFamily: AppFontFamily.display,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: label,
                filled: true,
                fillColor: AppColors.surfaceSoft,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: GharSewaButton(
                    label: 'Back',
                    variant: GharSewaButtonVariant.outlined,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GharSewaButton(
                    label: 'Submit',
                    onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showScheduleInspectionDialog() async {
    var scheduled = DateTime.now().add(const Duration(hours: 2));
    final noteCtrl = TextEditingController();

    final date = await showDatePicker(
      context: context,
      initialDate: scheduled,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(scheduled),
    );
    if (time == null || !mounted) return;
    scheduled = DateTime(date.year, date.month, date.day, time.hour, time.minute);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Inspection Time'),
        content: TextField(
          controller: noteCtrl,
          decoration: const InputDecoration(labelText: 'Note for customer (optional)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Schedule')),
        ],
      ),
    );
    if (ok == true) {
      await _runAction(
        () => ref.read(technicianRepositoryProvider).scheduleInspection(
              widget.bookingId,
              scheduled,
              noteCtrl.text.trim(),
            ),
        'Inspection scheduled!',
      );
    }
  }

  Future<void> _showQuotationDialog(BookingModel booking) async {
    if (_busy) return;
    final payload = await showDialog<_QuotationDraftPayload>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _QuotationFormDialog(
        booking: booking,
        bookingRef: _shortRef(booking.id),
      ),
    );

    if (payload != null && mounted) {
      await _runAction(
        () => ref.read(technicianRepositoryProvider).submitQuotation(
              widget.bookingId,
              labourCost: payload.labourCost.toStringAsFixed(2),
              materialCost: payload.materialCost.toStringAsFixed(2),
              additionalCost: payload.additionalCost.toStringAsFixed(2),
              items: payload.items,
              description: payload.note,
              validUntil: DateTime.now().add(Duration(hours: payload.validHours)),
            ),
        'Quotation sent to customer!',
      );
    }
  }

  Future<void> _showDirectAgreementDialog() async {
    final priceCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Propose Direct Price'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Agreed Price (NPR)'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Agreement Description'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Propose')),
        ],
      ),
    );

    if (ok == true && priceCtrl.text.trim().isNotEmpty && descCtrl.text.trim().isNotEmpty) {
      await _runAction(
        () => ref.read(technicianRepositoryProvider).proposeDirectAgreement(
              widget.bookingId,
              agreedPrice: priceCtrl.text.trim(),
              description: descCtrl.text.trim(),
            ),
        'Direct price proposal sent for customer approval!',
      );
    }
  }

  Future<void> _uploadPhoto(String attachmentType) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (file == null) return;
    final bytes = await file.xFile.readAsBytes();
    await _runAction(
      () => ref.read(technicianRepositoryProvider).uploadJobPhoto(
            widget.bookingId,
            bytes: bytes,
            fileName: file.name,
            attachmentType: attachmentType,
          ),
      'Uploaded $attachmentType photo.',
    );
  }

  String _shortRef(String id) {
    final cleaned = id.replaceAll('-', '');
    if (cleaned.length <= 6) return '#${cleaned.toUpperCase()}';
    return '#${cleaned.substring(0, 6).toUpperCase()}';
  }

  String _statusHeadline(String status) {
    return switch (status) {
      'REQUESTED' => 'New service request waiting for your response.',
      'ACCEPTED' => 'Request accepted. Review workflow next steps below.',
      'INSPECTION_SCHEDULED' => 'Site inspection is scheduled with the customer.',
      'INSPECTION_COMPLETED' => 'Inspection completed. Send a direct price or quotation.',
      'QUOTATION_SENT' => 'Quotation sent. Waiting for customer approval.',
      'QUOTATION_REJECTED' => 'Customer requested changes. You can submit a revised quote.',
      'CONFIRMED' => 'Customer approved! Tap Start Work when you begin on-site.',
      'IN_PROGRESS' => 'Job in progress. Upload photos and mark complete when finished.',
      'WORK_COMPLETED' => 'Work marked complete. Waiting for customer confirmation.',
      'COMPLETED' => 'Job completed and recorded in your history.',
      'CANCELLED' => 'This booking was cancelled.',
      'REJECTED' => 'You declined this booking request.',
      'DISPUTED' => 'Dispute raised and pending admin review.',
      _ => 'Manage this service job and track customer updates.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final bookingAsync = ref.watch(bookingDetailProvider(widget.bookingId));
    final quotesAsync = ref.watch(bookingQuotationsProvider(widget.bookingId));
    final historyAsync = ref.watch(bookingHistoryProvider(widget.bookingId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leadingWidth: 56,
        leading: const Center(child: GharSewaCircleBackButton()),
        title: const Text('Manage Job'),
      ),
      body: bookingAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => AsyncStateView(
          icon: Icons.error_outline,
          isError: true,
          title: 'Failed to load job',
          message: err.toString(),
          onRetry: _refreshAll,
        ),
        data: (b) {
          final canSendQuote =
              (b.bookingType == 'QUOTE_REQUIRED' && b.status == 'ACCEPTED') ||
              (b.bookingType == 'INSPECTION_FIRST' && b.status == 'INSPECTION_COMPLETED') ||
              b.status == 'QUOTATION_REJECTED';

          final canCancel = {
            'ACCEPTED',
            'INSPECTION_SCHEDULED',
            'INSPECTION_COMPLETED',
            'QUOTATION_SENT',
            'QUOTATION_REJECTED',
            'CONFIRMED',
          }.contains(b.status);

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _refreshAll,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                // Contextual job banner
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderSoft),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.hearth,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.handyman_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _shortRef(b.id),
                              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: AppColors.hearth,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _statusHeadline(b.status),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppStatusBadge(status: b.status),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Main job summary ledger card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.borderSoft),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Customer details
                      Row(
                        children: [
                          ProfileAvatar(
                            name: b.customerName.isNotEmpty ? b.customerName : 'Customer',
                            photoUrl: b.customerPhoto,
                            radius: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  b.customerName.isNotEmpty ? b.customerName : 'Customer',
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (b.customerPhone.trim().isNotEmpty)
                                  Text(
                                    b.customerPhone,
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                  ),
                              ],
                            ),
                          ),
                          UrgencyBadge(urgency: b.urgency),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Divider(height: 1, color: AppColors.borderSoft),
                      const SizedBox(height: 14),
                      Text(
                        b.problemName.trim().isNotEmpty ? b.problemName : b.serviceName,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontFamily: AppFontFamily.display,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      if (b.problemName.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Service: ${b.serviceName}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Booking Type: ${b.bookingTypeLabel}',
                              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Preferred: ${formatPreferredSchedule(b.preferredDatetime)}',
                              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Address: ${b.address.label} — ${b.address.fullLine}',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      if (b.serviceLatitude != null && b.serviceLongitude != null) ...[
                        const SizedBox(height: 12),
                        BookingMapWidget(
                          latitude: b.serviceLatitude!,
                          longitude: b.serviceLongitude!,
                          interactive: false,
                          height: 180,
                        ),
                      ],
                      if (b.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'PROBLEM DESCRIPTION',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSubtle,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                b.description,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: AppColors.textSecondary,
                                      height: 1.45,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (b.customerNotes.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.warningSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.warning.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'CUSTOMER IMPORTANT NOTES',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.warning,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                b.customerNotes,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: AppColors.textPrimary,
                                      height: 1.4,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (b.finalPrice != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.payments_outlined,
                                color: AppColors.primary,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Confirmed Price: NPR ${b.finalPrice}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                if (b.customerPhotos.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  CustomerProblemPhotosSection(photos: b.customerPhotos),
                ],

                const SizedBox(height: AppSpacing.lg),
                // Context-aware Technician Actions
                if (b.status == 'REQUESTED') ...[
                  Row(
                    children: [
                      Expanded(
                        child: GharSewaButton(
                          label: 'Reject',
                          variant: GharSewaButtonVariant.danger,
                          isLoading: _busy,
                          onPressed: () async {
                            final reason = await _promptText('Reject Request', 'Reason (optional)');
                            if (reason != null) {
                              await _runAction(
                                () => ref.read(technicianRepositoryProvider).rejectBooking(b.id, reason),
                                'Request rejected.',
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: GharSewaButton(
                          label: 'Accept',
                          isLoading: _busy,
                          onPressed: () => _runAction(
                            () => ref.read(technicianRepositoryProvider).acceptBooking(b.id),
                            'Request accepted!',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (b.status == 'ACCEPTED' && b.bookingType == 'INSPECTION_FIRST') ...[
                  GharSewaButton(
                    label: 'Schedule Site Inspection',
                    isLoading: _busy,
                    onPressed: _showScheduleInspectionDialog,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (b.status == 'INSPECTION_SCHEDULED') ...[
                  GharSewaButton(
                    label: 'Mark Inspection Completed',
                    isLoading: _busy,
                    onPressed: () async {
                      final notes = await _promptText('Complete Inspection', 'Inspection findings / notes');
                      if (notes != null) {
                        await _runAction(
                          () => ref.read(technicianRepositoryProvider).completeInspection(b.id, notes),
                          'Inspection marked completed.',
                        );
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (b.status == 'INSPECTION_COMPLETED') ...[
                  GharSewaButton(
                    label: 'Propose Direct Price Agreement',
                    variant: GharSewaButtonVariant.outlined,
                    isLoading: _busy,
                    onPressed: _showDirectAgreementDialog,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (canSendQuote) ...[
                  GharSewaButton(
                    label: b.status == 'QUOTATION_REJECTED'
                        ? 'Submit Revised Quotation'
                        : 'Submit Itemized Quotation',
                    isLoading: _busy,
                    onPressed: () => _showQuotationDialog(b),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (b.status == 'CONFIRMED') ...[
                  GharSewaButton(
                    label: 'Start Work',
                    isLoading: _busy,
                    onPressed: () => _runAction(
                      () => ref.read(technicianRepositoryProvider).startWork(b.id),
                      'Job started!',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (b.status == 'IN_PROGRESS' ||
                    b.beforePhotos.isNotEmpty ||
                    b.afterPhotos.isNotEmpty) ...[
                  BookingPhotosSection(
                    beforePhotos: b.beforePhotos,
                    afterPhotos: b.afterPhotos,
                    canUpload: b.status == 'IN_PROGRESS',
                    busy: _busy,
                    onUploadBefore: () => _uploadPhoto('BEFORE_PHOTO'),
                    onUploadAfter: () => _uploadPhoto('AFTER_PHOTO'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (b.status == 'IN_PROGRESS') ...[
                  GharSewaButton(
                    label: 'Mark Work Completed',
                    isLoading: _busy,
                    onPressed: () => _runAction(
                      () => ref.read(technicianRepositoryProvider).completeWork(b.id),
                      'Job marked completed. Waiting for customer confirmation.',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  GharSewaButton(
                    label: 'Raise Dispute',
                    variant: GharSewaButtonVariant.danger,
                    isLoading: _busy,
                    onPressed: () async {
                      final reason = await _promptText('Raise Dispute', 'Describe the issue');
                      if (reason != null && reason.isNotEmpty) {
                        await _runAction(
                          () => ref.read(customerRepositoryProvider).disputeBooking(b.id, reason),
                          'Dispute raised for admin review.',
                        );
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (canCancel) ...[
                  GharSewaButton(
                    label: 'Cancel Booking',
                    variant: GharSewaButtonVariant.danger,
                    isLoading: _busy,
                    onPressed: () async {
                      final reason = await _promptText('Cancel Booking', 'Cancellation reason');
                      if (reason != null && reason.isNotEmpty) {
                        await _runAction(
                          () => ref.read(customerRepositoryProvider).cancelBooking(b.id, reason),
                          'Booking cancelled.',
                        );
                      }
                    },
                  ),
                ],

                // Quotations list
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'QUOTATIONS',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.textSubtle,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                quotesAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (err, _) => Text('Failed to load quotations: $err'),
                  data: (quotes) => quotes.isEmpty
                      ? Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderSoft),
                          ),
                          child: const Text(
                            'No quotations submitted yet.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : Column(
                          children: quotes
                              .map(
                                (q) => Padding(
                                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                                  child: Container(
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
                                            Expanded(
                                              child: Text(
                                                'v${q.version} — NPR ${q.totalAmount}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 15,
                                                ),
                                              ),
                                            ),
                                            AppStatusBadge(status: q.status),
                                          ],
                                        ),
                                        if (q.items.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          for (final item in q.items)
                                            Padding(
                                              padding: const EdgeInsets.only(bottom: 4),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      '${item.name} (${item.quantity % 1 == 0 ? item.quantity.toInt() : item.quantity} × NPR ${item.unitPrice})',
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        color: AppColors.textSecondary,
                                                      ),
                                                    ),
                                                  ),
                                                  Text(
                                                    'NPR ${item.total}',
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                        const SizedBox(height: 4),
                                        Text(
                                          'Labour NPR ${q.labourCost} · Materials NPR ${q.materialCost} · Extra NPR ${q.additionalCost}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSubtle,
                                          ),
                                        ),
                                        if (q.description.trim().isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            q.description,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),

                // History
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'ACTIVITY HISTORY',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.textSubtle,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                historyAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (err, _) => Text('Failed to load history: $err'),
                  data: (logs) => Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderSoft),
                    ),
                    child: Column(
                      children: [
                        for (int i = 0; i < logs.length; i++) ...[
                          ListTile(
                            leading: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.history_rounded,
                                color: AppColors.primary,
                                size: 18,
                              ),
                            ),
                            title: Text(
                              logs[i].action.replaceAll('_', ' '),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              logs[i].note.isNotEmpty ? logs[i].note : logs[i].toStatus,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          if (i < logs.length - 1)
                            const Divider(
                              height: 1,
                              indent: 64,
                              color: AppColors.borderSoft,
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _QuotationDraftPayload {
  const _QuotationDraftPayload({
    required this.items,
    required this.labourCost,
    required this.materialCost,
    required this.additionalCost,
    required this.totalAmount,
    required this.validHours,
    required this.note,
  });

  final List<QuotationItemModel> items;
  final double labourCost;
  final double materialCost;
  final double additionalCost;
  final double totalAmount;
  final int validHours;
  final String note;
}

class _QuotationItemControllers {
  final nameCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final unitPriceCtrl = TextEditingController();

  double get lineTotal {
    final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
    final price = double.tryParse(unitPriceCtrl.text.trim()) ?? 0;
    if (qty <= 0 || price < 0) return 0;
    return qty * price;
  }

  void dispose() {
    nameCtrl.dispose();
    descCtrl.dispose();
    qtyCtrl.dispose();
    unitPriceCtrl.dispose();
  }
}

class _QuotationFormDialog extends StatefulWidget {
  const _QuotationFormDialog({
    required this.booking,
    required this.bookingRef,
  });

  final BookingModel booking;
  final String bookingRef;

  @override
  State<_QuotationFormDialog> createState() => _QuotationFormDialogState();
}

class _QuotationFormDialogState extends State<_QuotationFormDialog> {
  final List<_QuotationItemControllers> _itemRows = [_QuotationItemControllers()];
  final _labourCtrl = TextEditingController(text: '0');
  final _additionalCtrl = TextEditingController(text: '0');
  final _descCtrl = TextEditingController();
  int _validHours = 48;
  String? _error;

  @override
  void dispose() {
    for (final row in _itemRows) {
      row.dispose();
    }
    _labourCtrl.dispose();
    _additionalCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  double get _itemsSubtotal => _itemRows.fold(0.0, (sum, r) => sum + r.lineTotal);

  double get _labourAmount {
    final v = double.tryParse(_labourCtrl.text.trim().isEmpty ? '0' : _labourCtrl.text.trim());
    return (v != null && v >= 0) ? v : 0;
  }

  double get _additionalAmount {
    final v = double.tryParse(
      _additionalCtrl.text.trim().isEmpty ? '0' : _additionalCtrl.text.trim(),
    );
    return (v != null && v >= 0) ? v : 0;
  }

  double get _grandTotal => _itemsSubtotal + _labourAmount + _additionalAmount;

  Future<void> _reviewAndConfirm() async {
    final builtItems = <QuotationItemModel>[];

    for (int i = 0; i < _itemRows.length; i++) {
      final row = _itemRows[i];
      final name = row.nameCtrl.text.trim();
      final desc = row.descCtrl.text.trim();
      final priceRaw = row.unitPriceCtrl.text.trim();
      final qtyRaw = row.qtyCtrl.text.trim();
      final parsedPrice = double.tryParse(priceRaw.isEmpty ? '0' : priceRaw);

      final isBlankRow = name.isEmpty && desc.isEmpty && priceRaw.isEmpty;
      if (isBlankRow) continue;

      if (name.isEmpty) {
        setState(() => _error = 'Please enter a name for Item #${i + 1}.');
        return;
      }
      final qty = double.tryParse(qtyRaw);
      if (qty == null || qty <= 0) {
        setState(() => _error = 'Quantity for "$name" must be greater than 0.');
        return;
      }
      if (parsedPrice == null || parsedPrice < 0) {
        setState(() => _error = 'Unit price for "$name" must be 0 or higher.');
        return;
      }
      final lineTotal = qty * parsedPrice;
      builtItems.add(
        QuotationItemModel(
          name: name,
          description: desc,
          quantity: qty,
          unitPrice: parsedPrice.toStringAsFixed(2),
          total: lineTotal.toStringAsFixed(2),
        ),
      );
    }

    final labourText = _labourCtrl.text.trim();
    final additionalText = _additionalCtrl.text.trim();
    final labour = double.tryParse(labourText.isEmpty ? '0' : labourText);
    final additional = double.tryParse(additionalText.isEmpty ? '0' : additionalText);

    if (labour == null || labour < 0) {
      setState(() => _error = 'Labour charge must be 0 or higher.');
      return;
    }
    if (additional == null || additional < 0) {
      setState(() => _error = 'Additional charge must be 0 or higher.');
      return;
    }

    final materialSum = builtItems.fold<double>(
      0.0,
      (sum, item) => sum + (double.tryParse(item.total) ?? 0),
    );
    final grandTotal = materialSum + labour + additional;

    if (grandTotal <= 0) {
      setState(
        () => _error = 'Add at least one item or enter a labour/additional charge above NPR 0.',
      );
      return;
    }

    setState(() => _error = null);

    final payload = _QuotationDraftPayload(
      items: builtItems,
      labourCost: labour,
      materialCost: materialSum,
      additionalCost: additional,
      totalAmount: grandTotal,
      validHours: _validHours,
      note: _descCtrl.text.trim(),
    );

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _QuotationConfirmationDialog(
        booking: widget.booking,
        bookingRef: widget.bookingRef,
        payload: payload,
      ),
    );

    if (confirmed == true && mounted) {
      Navigator.pop(context, payload);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Submit Itemized Quotation'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'QUOTATION ITEMS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSubtle,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 8),
              for (int i = 0; i < _itemRows.length; i++) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderSoft),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Item #${i + 1}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          if (_itemRows.length > 1)
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  final removed = _itemRows.removeAt(i);
                                  removed.dispose();
                                });
                              },
                              icon: const Icon(Icons.delete_outline_rounded, size: 18),
                              color: AppColors.error,
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(4),
                              tooltip: 'Remove item',
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _itemRows[i].nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Item Name',
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _itemRows[i].descCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Item Description (optional)',
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _itemRows[i].qtyCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Qty',
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _itemRows[i].unitPriceCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Unit Price (NPR)',
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'Line Total: NPR ${_itemRows[i].lineTotal.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _itemRows.add(_QuotationItemControllers())),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                  label: const Text('Add Item'),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: _labourCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Labour / Service Charge (NPR, optional)',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _additionalCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Additional Charges (NPR, optional)',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Items Subtotal: NPR ${_itemsSubtotal.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Total Quotation: NPR ${_grandTotal.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                initialValue: _validHours,
                decoration: const InputDecoration(labelText: 'Valid For'),
                items: const [
                  DropdownMenuItem(value: 24, child: Text('24 hours')),
                  DropdownMenuItem(value: 48, child: Text('48 hours')),
                  DropdownMenuItem(value: 72, child: Text('3 days')),
                ],
                onChanged: (v) => setState(() => _validHours = v ?? 48),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Optional Message / Note',
                  hintText: 'Add an optional note for the customer (can be left blank)',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            minimumSize: const Size(0, 42),
          ),
          onPressed: _reviewAndConfirm,
          child: const Text('Send Quotation'),
        ),
      ],
    );
  }
}

class _QuotationConfirmationDialog extends StatefulWidget {
  const _QuotationConfirmationDialog({
    required this.booking,
    required this.bookingRef,
    required this.payload,
  });

  final BookingModel booking;
  final String bookingRef;
  final _QuotationDraftPayload payload;

  @override
  State<_QuotationConfirmationDialog> createState() => _QuotationConfirmationDialogState();
}

class _QuotationConfirmationDialogState extends State<_QuotationConfirmationDialog> {
  bool _submitting = false;

  Widget _summaryRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSubtle,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: bold ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final p = widget.payload;
    final customerName = b.customerName.trim().isNotEmpty ? b.customerName : 'Customer';
    final problemName = b.problemName.trim().isNotEmpty ? b.problemName : b.serviceName;

    return AlertDialog(
      title: const Text('Are you sure you want to send this quotation?'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _summaryRow('Customer', customerName),
              _summaryRow('Booking Ref', widget.bookingRef),
              _summaryRow('Service Type', b.serviceName),
              _summaryRow('Problem Name', problemName),
              if (p.items.isNotEmpty) ...[
                const SizedBox(height: 6),
                const Text(
                  'QUOTATION ITEMS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSubtle,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 6),
                for (final item in p.items)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderSoft),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Text(
                              'NPR ${item.total}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        if (item.description.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            item.description,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 2),
                        Text(
                          'Qty: ${item.quantity % 1 == 0 ? item.quantity.toInt() : item.quantity} × Unit Price: NPR ${item.unitPrice}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const Divider(height: 18, color: AppColors.borderSoft),
              if (p.labourCost > 0)
                _summaryRow('Labour Charges', 'NPR ${p.labourCost.toStringAsFixed(2)}'),
              if (p.additionalCost > 0)
                _summaryRow('Additional Charges', 'NPR ${p.additionalCost.toStringAsFixed(2)}'),
              _summaryRow(
                'Final Total',
                'NPR ${p.totalAmount.toStringAsFixed(2)}',
                bold: true,
              ),
              if (p.note.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                const Text(
                  'TECHNICIAN NOTE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSubtle,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  p.note,
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            minimumSize: const Size(0, 42),
          ),
          onPressed: _submitting
              ? null
              : () {
                  setState(() => _submitting = true);
                  Navigator.pop(context, true);
                },
          child: const Text('Confirm & Send'),
        ),
      ],
    );
  }
}
