import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/support_contact_launcher.dart';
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
import 'create_price_estimate_screen.dart';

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

  Future<void> _openPriceEstimatePage(BookingModel booking) async {
    if (_busy) return;
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CreatePriceEstimateScreen(
          bookingId: booking.id,
          initialBooking: booking,
        ),
      ),
    );
    if (sent == true && mounted) {
      await _refreshAll();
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

  String _statusHeadline(String status, {bool isManaged = false}) {
    if (isManaged) {
      return switch (status) {
        'REQUESTED' || 'TECHNICIAN_ASSIGNED' =>
          'New job assignment. Reply to GHARSEWA Support on WhatsApp or Phone to confirm availability.',
        'ACCEPTED' || 'TECHNICIAN_ACCEPTED' =>
          'Assignment confirmed. Review requirements and share your Price Estimate with Support.',
        'ESTIMATE_RECEIVED' =>
          'Price Estimate recorded by Support and under review.',
        'INSPECTION_SCHEDULED' => 'On-site inspection scheduled by GHARSEWA Support.',
        'INSPECTION_COMPLETED' =>
          'Inspection recorded. Share your Price Estimate with GHARSEWA Support.',
        'QUOTATION_SENT' || 'AWAITING_CUSTOMER_APPROVAL' =>
          'Price Estimate sent to customer. Support will notify you once approved.',
        'QUOTATION_REJECTED' =>
          'Estimate declined. Share revised pricing with GHARSEWA Support.',
        'CONFIRMED' => 'Approved! Coordinate arrival with GHARSEWA Support before starting.',
        'IN_PROGRESS' =>
          'Work in progress. Share Before & After photos with GHARSEWA Support on WhatsApp.',
        'WORK_SUBMITTED' => 'Completion reported & photos uploaded. Waiting for review.',
        'WORK_REJECTED' =>
          'Rework requested. Contact GHARSEWA Support for updated instructions.',
        'AWAITING_PAYMENT' =>
          'Work approved! Customer payment is pending with GHARSEWA.',
        'ON_HOLD' => 'This booking is currently placed on hold by GHARSEWA Support.',
        'COMPLETED' => 'Completed & verified. Earnings recorded in your Earnings tab.',
        'CANCELLED' => 'This booking was cancelled.',
        'REJECTED' || 'TECHNICIAN_DECLINED' => 'Assignment declined.',
        'DISPUTED' => 'Dispute under admin review.',
        _ => 'View assigned job details and coordinate via GHARSEWA Support.',
      };
    }
    return switch (status) {
      'REQUESTED' || 'TECHNICIAN_ASSIGNED' =>
        'New service assignment waiting for your response.',
      'ACCEPTED' || 'TECHNICIAN_ACCEPTED' =>
        'Assignment accepted. Exact service address is unlocked below.',
      'ESTIMATE_RECEIVED' =>
        'Price Estimate submitted and currently under Support review.',
      'INSPECTION_SCHEDULED' => 'Site inspection is scheduled.',
      'INSPECTION_COMPLETED' =>
        'Inspection completed. Prepare an itemised Price Estimate.',
      'QUOTATION_SENT' || 'AWAITING_CUSTOMER_APPROVAL' =>
        'Price Estimate sent to customer. Waiting for approval.',
      'QUOTATION_REJECTED' =>
        'Price Estimate declined. Submit an updated estimate if needed.',
      'CONFIRMED' => 'Approved! Tap Start Work when you begin on-site.',
      'IN_PROGRESS' =>
        'Job in progress. Upload Before & After photos and submit work when finished.',
      'WORK_SUBMITTED' => 'Work submitted with photos. Waiting for customer review.',
      'WORK_REJECTED' =>
        'Rework requested by customer. Review notes, upload updated photos, and resubmit.',
      'AWAITING_PAYMENT' =>
        'Customer confirmed work! Waiting for online payment verification.',
      'ON_HOLD' => 'This booking is currently placed on hold by GHARSEWA Support.',
      'COMPLETED' => 'Payment confirmed and booking completed.',
      'CANCELLED' => 'This booking was cancelled.',
      'REJECTED' || 'TECHNICIAN_DECLINED' => 'You declined this assignment.',
      'DISPUTED' => 'Dispute raised and pending admin review.',
      _ => 'Manage this service job and track updates.',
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
        title: const Text('Job Details'),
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
              (b.bookingType == 'QUOTE_REQUIRED' &&
                  (b.status == 'ACCEPTED' || b.status == 'TECHNICIAN_ACCEPTED')) ||
              (b.bookingType == 'INSPECTION_FIRST' && b.status == 'INSPECTION_COMPLETED') ||
              b.status == 'QUOTATION_REJECTED';

          final canCancel = {
            'ACCEPTED',
            'TECHNICIAN_ACCEPTED',
            'INSPECTION_SCHEDULED',
            'INSPECTION_COMPLETED',
            'QUOTATION_SENT',
            'ESTIMATE_RECEIVED',
            'AWAITING_CUSTOMER_APPROVAL',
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
                              _statusHeadline(b.status, isManaged: b.isManaged),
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
                                  )
                                else if (b.isManaged) ...[
                                  const Text(
                                    'Coordinated via GHARSEWA Support',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Builder(
                                    builder: (context) {
                                      final cfg = ref
                                              .watch(platformConfigProvider)
                                              .asData
                                              ?.value ??
                                          const PlatformConfigModel();
                                      return Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        children: [
                                          TextButton.icon(
                                            onPressed: () =>
                                                SupportContactLauncher
                                                    .openWhatsApp(
                                              whatsappNumber:
                                                  cfg.supportWhatsapp,
                                              message:
                                                  'Namaste GHARSEWA Support, regarding assigned Job ${_shortRef(b.id)} (${b.serviceName}).',
                                            ),
                                            icon: const Icon(
                                                Icons.chat_outlined,
                                                size: 14),
                                            label:
                                                const Text('WhatsApp Support'),
                                            style: TextButton.styleFrom(
                                              padding: EdgeInsets.zero,
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                              foregroundColor:
                                                  AppColors.success,
                                            ),
                                          ),
                                          TextButton.icon(
                                            onPressed: () =>
                                                SupportContactLauncher
                                                    .callPhone(
                                              phoneNumber: cfg.supportPhone,
                                            ),
                                            icon: const Icon(
                                                Icons.call_outlined,
                                                size: 14),
                                            label: const Text('Call'),
                                            style: TextButton.styleFrom(
                                              padding: EdgeInsets.zero,
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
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
                // Context-aware Technician Actions (Direct mode only; Managed mode is Support-operated)
                if (b.isManaged) ...[
                  Builder(
                    builder: (context) {
                      final cfg = ref
                              .watch(platformConfigProvider)
                              .asData
                              ?.value ??
                          const PlatformConfigModel();
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.support_agent_rounded, color: AppColors.primary, size: 18),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Coordinated by GHARSEWA Support',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.hearth,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'This job is view-only in Managed mode. Share your availability, inspection findings, Price Estimates, Before/After photos, and completion updates directly with GHARSEWA Support.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: GharSewaButton(
                                    label: 'WhatsApp Support',
                                    icon: Icons.chat_outlined,
                                    onPressed: () => SupportContactLauncher.openWhatsApp(
                                      whatsappNumber: cfg.supportWhatsapp,
                                      message:
                                          'Namaste GHARSEWA Support, update on assigned Job ${_shortRef(b.id)} (${b.serviceName}).',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: GharSewaButton(
                                    label: 'Call Support',
                                    variant: GharSewaButtonVariant.outlined,
                                    icon: Icons.call_outlined,
                                    onPressed: () => SupportContactLauncher.callPhone(
                                      phoneNumber: cfg.supportPhone,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (!b.isManaged &&
                    (b.status == 'REQUESTED' || b.status == 'TECHNICIAN_ASSIGNED')) ...[
                  if (b.isManaged)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.infoSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.lock_outline, size: 18, color: AppColors.info),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Accept this assignment to unlock exact street address and map coordinates.',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.hearth,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: GharSewaButton(
                          label: b.isManaged ? 'Decline' : 'Reject',
                          variant: GharSewaButtonVariant.danger,
                          isLoading: _busy,
                          onPressed: () async {
                            final reason = await _promptText('Decline Assignment', 'Reason (optional)');
                            if (reason != null) {
                              await _runAction(
                                () => ref.read(technicianRepositoryProvider).rejectBooking(b.id, reason),
                                'Assignment declined.',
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
                            'Assignment accepted!',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (!b.isManaged &&
                    (b.status == 'ACCEPTED' || b.status == 'TECHNICIAN_ACCEPTED') &&
                    b.bookingType == 'INSPECTION_FIRST') ...[
                  GharSewaButton(
                    label: 'Schedule Site Inspection',
                    isLoading: _busy,
                    onPressed: _showScheduleInspectionDialog,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (!b.isManaged && b.status == 'INSPECTION_SCHEDULED') ...[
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
                if (b.status == 'INSPECTION_COMPLETED' && !b.isManaged) ...[
                  GharSewaButton(
                    label: 'Propose Direct Price Agreement',
                    variant: GharSewaButtonVariant.outlined,
                    isLoading: _busy,
                    onPressed: _showDirectAgreementDialog,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (!b.isManaged && canSendQuote) ...[
                  GharSewaButton(
                    label: b.status == 'QUOTATION_REJECTED'
                        ? 'Update Price Estimate'
                        : 'Create Price Estimate',
                    icon: Icons.receipt_long_outlined,
                    isLoading: _busy,
                    onPressed: () => _openPriceEstimatePage(b),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (!b.isManaged && b.status == 'CONFIRMED') ...[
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
                    b.status == 'WORK_SUBMITTED' ||
                    b.status == 'WORK_REJECTED' ||
                    b.status == 'AWAITING_PAYMENT' ||
                    b.status == 'COMPLETED' ||
                    b.status == 'DISPUTED' ||
                    b.beforePhotos.isNotEmpty ||
                    b.afterPhotos.isNotEmpty) ...[
                  BookingPhotosSection(
                    beforePhotos: b.beforePhotos,
                    afterPhotos: b.afterPhotos,
                    canUpload: !b.isManaged &&
                        (b.status == 'IN_PROGRESS' || b.status == 'WORK_REJECTED'),
                    busy: _busy,
                    onUploadBefore: () => _uploadPhoto('BEFORE_PHOTO'),
                    onUploadAfter: () => _uploadPhoto('AFTER_PHOTO'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (!b.isManaged &&
                    (b.status == 'IN_PROGRESS' || b.status == 'WORK_REJECTED')) ...[
                  if (b.isManaged && b.afterPhotos.isEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.warningSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Upload at least 1 After Work photo before submitting completed work.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.warning,
                        ),
                      ),
                    ),
                  GharSewaButton(
                    label: b.status == 'WORK_REJECTED'
                        ? 'Resubmit Completed Work'
                        : 'Mark Work Completed',
                    isLoading: _busy,
                    onPressed: () => _runAction(
                      () => ref.read(technicianRepositoryProvider).completeWork(b.id),
                      'Work submitted for customer review and payment.',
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
                if (!b.isManaged && canCancel) ...[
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

                if (b.paymentSummary != null) ...[
                  const SizedBox(height: AppSpacing.md),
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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'PAYMENT STATUS',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSubtle,
                                letterSpacing: 0.7,
                              ),
                            ),
                            AppStatusBadge(status: b.paymentSummary!.status),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${b.paymentSummary!.currency} ${b.paymentSummary!.amount} via ${b.paymentSummary!.methodLabel}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppColors.hearth,
                          ),
                        ),
                        if (b.paymentSummary!.transactionReference.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Ref: ${b.paymentSummary!.transactionReference}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                // Price Estimates list
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'PRICE ESTIMATES',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.textSubtle,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                quotesAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (err, _) => Text('Failed to load price estimates: $err'),
                  data: (quotes) => quotes.isEmpty
                      ? Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderSoft),
                          ),
                          child: const Text(
                            'No price estimates sent yet.',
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
                                                'Price Estimate v${q.version} — NPR ${q.totalAmount}',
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
                                                      '${item.name} (${item.quantityDisplay} × NPR ${item.unitPrice})',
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
                                          'Labour NPR ${q.labourCost} · Materials NPR ${q.materialCost} · Extra NPR ${q.additionalCost}'
                                          '${q.additionalChargeDescription.isNotEmpty ? ' (${q.additionalChargeDescription})' : ''}',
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
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  logs[i].note.isNotEmpty ? logs[i].note : logs[i].toStatus,
                                  style: const TextStyle(fontSize: 13),
                                ),
                                if ((logs[i].decisionMakerName ?? '').isNotEmpty ||
                                    (logs[i].recordedByName ?? '').isNotEmpty ||
                                    logs[i].communicationChannel.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 2,
                                    children: [
                                      if ((logs[i].decisionMakerName ?? '').isNotEmpty)
                                        Text(
                                          'Decision: ${logs[i].decisionMakerName}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      if ((logs[i].recordedByName ?? '').isNotEmpty)
                                        Text(
                                          'Recorded by: ${logs[i].recordedByName}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            color: AppColors.textSubtle,
                                          ),
                                        ),
                                      if (logs[i].communicationChannel.isNotEmpty)
                                        Text(
                                          'via ${logs[i].communicationChannel}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.accent,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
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
