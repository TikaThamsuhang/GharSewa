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
import '../data/customer_repository.dart';
import '../models/customer_models.dart';
import 'online_payment_screen.dart';

final bookingDetailProvider =
    FutureProvider.autoDispose.family<BookingModel, String>((ref, id) {
  return ref.watch(customerRepositoryProvider).fetchBookingDetail(id);
});

final bookingQuotationsProvider =
    FutureProvider.autoDispose.family<List<QuotationModel>, String>((ref, id) {
  return ref.watch(customerRepositoryProvider).fetchQuotations(id);
});

final bookingHistoryProvider =
    FutureProvider.autoDispose.family<List<BookingActivityLogModel>, String>((ref, id) {
  return ref.watch(customerRepositoryProvider).fetchBookingHistory(id);
});

class BookingDetailScreen extends ConsumerStatefulWidget {
  const BookingDetailScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<BookingDetailScreen> createState() =>
      _BookingDetailScreenState();
}

class _BookingDetailScreenState extends ConsumerState<BookingDetailScreen> {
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

  Future<void> _runAction(
    Future<void> Function() action,
    String successMessage,
  ) async {
    setState(() => _busy = true);
    try {
      await action();
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(successMessage)));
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

  /// Sajilo Sewa Booking Cancellation modal sheet adapted for cancellation, dispute & quote rejection.
  Future<String?> _showReasonSheet({
    required String title,
    required String subtitle,
    required String hint,
    required String submitLabel,
    bool requiredReason = true,
  }) async {
    final ctrl = TextEditingController();
    String? inlineError;

    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final bottomInset = MediaQuery.viewInsetsOf(sheetCtx).bottom;
          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg + bottomInset,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(sheetCtx).textTheme.titleLarge,
                        ),
                      ),
                      InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(sheetCtx).pop(),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: AppColors.hearth,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    subtitle,
                    style: Theme.of(sheetCtx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: ctrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: hint,
                      errorText: inlineError,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  GharSewaButton(
                    label: submitLabel,
                    variant: GharSewaButtonVariant.danger,
                    onPressed: () {
                      final trimmed = ctrl.text.trim();
                      if (requiredReason && trimmed.isEmpty) {
                        setSheetState(() => inlineError = 'Please enter a reason.');
                        return;
                      }
                      Navigator.of(sheetCtx).pop(trimmed);
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showReviewDialog() async {
    int rating = 5;
    final commentCtrl = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Rate & Review Service'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final star = i + 1;
                    return IconButton(
                      onPressed: () => setDlgState(() => rating = star),
                      icon: Icon(
                        star <= rating
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        color: AppColors.accent,
                        size: 30,
                      ),
                    );
                  }),
                ),
                TextField(
                  controller: commentCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Your feedback (optional)',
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
              child: const Text('Submit Review'),
            ),
          ],
        ),
      ),
    );
    if (submitted == true) {
      await _runAction(
        () => ref
            .read(customerRepositoryProvider)
            .submitReview(widget.bookingId, rating, commentCtrl.text.trim()),
        'Thank you for your review!',
      );
    }
  }

  Future<void> _showSupportOptionsSheet(BookingModel b) async {
    final config =
        ref.read(platformConfigProvider).asData?.value ?? const PlatformConfigModel();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Contact GHARSEWA Support',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Booking ${_shortRef(b.id)} • ${b.serviceName}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              ListTile(
                leading: const Icon(Icons.chat_outlined, color: AppColors.success),
                title: const Text('Chat on WhatsApp'),
                subtitle: Text('Pre-fills reference ${_shortRef(b.id)}'),
                onTap: () {
                  Navigator.pop(ctx);
                  SupportContactLauncher.openWhatsApp(
                    whatsappNumber: config.supportWhatsapp,
                    message:
                        'Namaste GHARSEWA Support, I need assistance with Booking ${_shortRef(b.id)} (${b.serviceName}).',
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.call_outlined, color: AppColors.primary),
                title: Text('Call Support (${config.supportPhone})'),
                onTap: () {
                  Navigator.pop(ctx);
                  SupportContactLauncher.callPhone(phoneNumber: config.supportPhone);
                },
              ),
              ListTile(
                leading: const Icon(Icons.report_problem_outlined, color: AppColors.warning),
                title: const Text('Submit Formal Complaint'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showComplaintDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showComplaintDialog() async {
    final subjectCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit Complaint'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: subjectCtrl,
                decoration: const InputDecoration(labelText: 'Subject'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Details'),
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
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (ok == true &&
        subjectCtrl.text.trim().isNotEmpty &&
        descCtrl.text.trim().isNotEmpty) {
      await _runAction(
        () => ref.read(customerRepositoryProvider).submitComplaint(
              widget.bookingId,
              subjectCtrl.text.trim(),
              descCtrl.text.trim(),
            ),
        'Complaint submitted to GHARSEWA support.',
      );
    }
  }

  String _shortRef(String id) {
    final cleaned = id.replaceAll('-', '');
    if (cleaned.length <= 6) return '#${cleaned.toUpperCase()}';
    return '#${cleaned.substring(0, 6).toUpperCase()}';
  }

  String _formatDateTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day} ${months[dt.month - 1]} ${dt.year} • $h:$m $period';
  }

  ({
    String title,
    String subtitle,
    Color bg,
    Color fg,
    IconData icon,
  }) _statusBannerInfo(BookingModel b) {
    final actorLabel = b.isManaged
        ? (b.technicianName.isNotEmpty ? b.technicianName : 'Your assigned specialist')
        : b.technicianName;
    return switch (b.status) {
      'REQUESTED' => (
          title: b.isManaged ? 'RECEIVED BY GHARSEWA SUPPORT' : 'AWAITING TECHNICIAN',
          subtitle: b.isManaged
              ? 'GHARSEWA Support is reviewing your request and assigning a verified technician.'
              : 'Waiting for $actorLabel to accept this request.',
          bg: AppColors.warningSoft,
          fg: AppColors.warning,
          icon: Icons.schedule_rounded,
        ),
      'TECHNICIAN_ASSIGNED' || 'TECHNICIAN_DECLINED' => (
          title: 'CONFIRMING TECHNICIAN',
          subtitle: 'GHARSEWA Support is coordinating availability with a verified specialist.',
          bg: AppColors.warningSoft,
          fg: AppColors.warning,
          icon: Icons.support_agent_outlined,
        ),
      'ACCEPTED' || 'TECHNICIAN_ACCEPTED' => (
          title: 'REQUEST ACCEPTED',
          subtitle: b.bookingType == 'QUOTE_REQUIRED'
              ? '$actorLabel accepted and a Price Estimate is being prepared.'
              : '$actorLabel accepted and GHARSEWA Support will confirm the inspection.',
          bg: AppColors.infoSoft,
          fg: AppColors.info,
          icon: Icons.thumb_up_alt_outlined,
        ),
      'ESTIMATE_RECEIVED' => (
          title: 'PRICE ESTIMATE IN REVIEW',
          subtitle: 'GHARSEWA Support is verifying the technician price estimate before sending it to you.',
          bg: AppColors.infoSoft,
          fg: AppColors.info,
          icon: Icons.receipt_long_outlined,
        ),
      'INSPECTION_SCHEDULED' => (
          title: 'INSPECTION SCHEDULED',
          subtitle: b.inspectionScheduledAt != null
              ? 'Visit scheduled for ${_formatDateTime(b.inspectionScheduledAt!)}.'
              : 'On-site inspection visit is scheduled.',
          bg: AppColors.warningSoft,
          fg: AppColors.warning,
          icon: Icons.event_available_outlined,
        ),
      'INSPECTION_COMPLETED' => (
          title: 'INSPECTION COMPLETED',
          subtitle: b.directAgreedPrice != null
              ? 'Review and approve the proposed price below to confirm work.'
              : 'Waiting for final price or price estimate.',
          bg: AppColors.accentSoft,
          fg: AppColors.accent,
          icon: Icons.fact_check_outlined,
        ),
      'QUOTATION_SENT' || 'AWAITING_CUSTOMER_APPROVAL' => (
          title: 'PRICE ESTIMATE READY',
          subtitle: b.isManaged
              ? 'Review the Price Estimate below and reply to GHARSEWA Support on WhatsApp or Phone to approve or request changes.'
              : 'Review the itemised Price Estimate below and accept or decline.',
          bg: AppColors.accentSoft,
          fg: AppColors.accent,
          icon: Icons.request_quote_outlined,
        ),
      'QUOTATION_REJECTED' => (
          title: 'PRICE ESTIMATE DECLINED',
          subtitle: 'An updated price estimate will be sent after review.',
          bg: AppColors.errorSoft,
          fg: AppColors.error,
          icon: Icons.edit_note_rounded,
        ),
      'CONFIRMED' => (
          title: 'BOOKING CONFIRMED',
          subtitle: b.scheduledAppointmentAt != null
              ? 'Appointment confirmed for ${_formatDateTime(b.scheduledAppointmentAt!)}.'
              : 'Price is agreed. Technician can begin scheduled work.',
          bg: AppColors.primarySoft,
          fg: AppColors.primary,
          icon: Icons.verified_outlined,
        ),
      'IN_PROGRESS' => (
          title: 'WORK IN PROGRESS',
          subtitle: '$actorLabel has started working on this job.',
          bg: AppColors.infoSoft,
          fg: AppColors.info,
          icon: Icons.construction_rounded,
        ),
      'WORK_SUBMITTED' => (
          title: 'WORK SUBMITTED FOR REVIEW',
          subtitle: b.isManaged
              ? 'Review the Before & After photos below and confirm with GHARSEWA Support on WhatsApp or Phone.'
              : 'Review the before & after photos below and confirm completion or request rework.',
          bg: AppColors.accentSoft,
          fg: AppColors.accent,
          icon: Icons.rate_review_outlined,
        ),
      'WORK_REJECTED' => (
          title: 'REWORK REQUESTED',
          subtitle: b.rejectionReason.isNotEmpty
              ? b.rejectionReason
              : 'You requested rework. GHARSEWA Support & the technician are notified.',
          bg: AppColors.errorSoft,
          fg: AppColors.error,
          icon: Icons.build_circle_outlined,
        ),
      'AWAITING_PAYMENT' => (
          title: 'AWAITING PAYMENT',
          subtitle: b.isManaged
              ? 'Pay directly in-app (eSewa / Khalti / Bank) or use the QR code below and share your screenshot with Support.'
              : 'Work approved! Complete online payment below to mark this booking completed.',
          bg: AppColors.warningSoft,
          fg: AppColors.warning,
          icon: Icons.payment_rounded,
        ),
      'COMPLETED' => (
          title: 'COMPLETED & PAID',
          subtitle: b.paymentSummary?.status == 'PAID'
              ? 'Verified payment recorded. View your payment receipt below.'
              : 'Completed job recorded in your history.',
          bg: AppColors.successSoft,
          fg: AppColors.success,
          icon: Icons.check_circle_outline_rounded,
        ),
      'ON_HOLD' => (
          title: 'BOOKING ON HOLD',
          subtitle: b.onHoldReason.isNotEmpty
              ? b.onHoldReason
              : 'GHARSEWA Support temporarily placed this booking on hold.',
          bg: AppColors.surfaceSoft,
          fg: AppColors.textSecondary,
          icon: Icons.pause_circle_outline_rounded,
        ),
      'DISPUTED' => (
          title: 'DISPUTE UNDER REVIEW',
          subtitle: b.disputeReason.isNotEmpty
              ? b.disputeReason
              : 'GHARSEWA admin support is reviewing this booking.',
          bg: AppColors.errorSoft,
          fg: AppColors.error,
          icon: Icons.gavel_rounded,
        ),
      'REJECTED' => (
          title: 'REQUEST DECLINED',
          subtitle: b.rejectionReason.isNotEmpty
              ? b.rejectionReason
              : 'The technician declined this request.',
          bg: AppColors.surfaceSoft,
          fg: AppColors.textSecondary,
          icon: Icons.block_rounded,
        ),
      _ => (
          title: b.status.replaceAll('_', ' '),
          subtitle: b.cancellationReason.isNotEmpty
              ? b.cancellationReason
              : 'See booking timeline below.',
          bg: AppColors.surfaceSoft,
          fg: AppColors.textSecondary,
          icon: Icons.info_outline_rounded,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final bookingAsync = ref.watch(bookingDetailProvider(widget.bookingId));
    final quotesAsync = ref.watch(bookingQuotationsProvider(widget.bookingId));
    final historyAsync = ref.watch(bookingHistoryProvider(widget.bookingId));
    final platformConfig =
        ref.watch(platformConfigProvider).asData?.value ?? const PlatformConfigModel();

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: const GharSewaCircleBackButton(),
        title: Text('Booking ${_shortRef(widget.bookingId)}'),
      ),
      body: bookingAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => AsyncStateView(
          icon: Icons.error_outline_rounded,
          isError: true,
          title: 'Could not load booking',
          message: err.toString(),
          onRetry: _refreshAll,
        ),
        data: (b) {
          final isCancellable = {
            'REQUESTED',
            'TECHNICIAN_ASSIGNED',
            'TECHNICIAN_ACCEPTED',
            'TECHNICIAN_DECLINED',
            'ACCEPTED',
            'INSPECTION_SCHEDULED',
            'INSPECTION_COMPLETED',
            'ESTIMATE_RECEIVED',
            'AWAITING_CUSTOMER_APPROVAL',
            'QUOTATION_SENT',
            'QUOTATION_REJECTED',
            'CONFIRMED',
            'ON_HOLD',
          }.contains(b.status);

          final canDispute = b.status == 'IN_PROGRESS' ||
              b.status == 'WORK_SUBMITTED' ||
              b.status == 'WORK_REJECTED' ||
              (b.status == 'COMPLETED' && b.customerConfirmedAt == null);

          final banner = _statusBannerInfo(b);

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _refreshAll,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              children: [
                // Top Status Banner (Booking Details & Booking Cancelled pattern)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: banner.bg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: banner.fg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(banner.icon, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              banner.title,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: banner.fg,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              banner.subtitle,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.hearth,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                if (b.isManaged) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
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
                                'Managed by GHARSEWA Support',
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
                          'This screen gives you live booking updates, Price Estimates, photos, and payment details. To approve an estimate, reschedule, or confirm work, simply message or call our Support team.',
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
                                  whatsappNumber: platformConfig.supportWhatsapp,
                                  message:
                                      'Namaste GHARSEWA Support, regarding my Booking ${_shortRef(b.id)} (${b.serviceName}).',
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
                                  phoneNumber: platformConfig.supportPhone,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Service & Price Summary Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderSoft),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          if (b.isManaged)
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: AppColors.primarySoft,
                              child: const Icon(
                                Icons.verified_user_outlined,
                                color: AppColors.primary,
                              ),
                            )
                          else
                            ProfileAvatar(
                              name: b.technicianName.isNotEmpty
                                  ? b.technicianName
                                  : 'Assigned Pro',
                              photoUrl: b.technicianPhoto,
                              radius: 24,
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  b.serviceName,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        color: AppColors.hearth,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    if (b.technicianVerified || b.isManaged) ...[
                                      const Icon(
                                        Icons.verified_rounded,
                                        size: 13.5,
                                        color: AppColors.success,
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    Flexible(
                                      child: Text(
                                        b.isManaged
                                            ? (b.technicianName.isNotEmpty
                                                ? b.technicianName
                                                : 'Coordinated by GHARSEWA Support')
                                            : b.technicianName,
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
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 22, color: AppColors.borderSoft),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: Text(
                              'Confirmed Total',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.hearth,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              b.finalPrice != null
                                  ? 'NPR ${b.finalPrice}'
                                  : 'Pending approval',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontFamily: AppFontFamily.display,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: b.finalPrice != null
                                    ? AppColors.accent
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'Settlement method',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSubtle,
                              ),
                            ),
                          ),
                          SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              'Online payment via GHARSEWA',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // Key-Value BOOKING DETAILS Ledger (Booking Details.jpg)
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
                        'BOOKING DETAILS',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              letterSpacing: 0.7,
                            ),
                      ),
                      const SizedBox(height: 12),
                      if (b.problemName.trim().isNotEmpty)
                        _detailRow('Problem Name', b.problemName),
                      _detailRow('Booking Type', b.bookingTypeLabel),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 112,
                              child: Text(
                                'Urgency',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSubtle,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            UrgencyBadge(urgency: b.urgency),
                          ],
                        ),
                      ),
                      _detailRow(
                        'Preferred Schedule',
                        formatPreferredSchedule(b.preferredDatetime),
                      ),
                      _detailRow(
                        'Address',
                        '${b.address.label} — ${b.address.fullLine}',
                      ),
                      if (b.locationLandmark.trim().isNotEmpty)
                        _detailRow('Landmark', b.locationLandmark),
                      if (b.scheduledAppointmentAt != null)
                        _detailRow(
                          'Appointment',
                          _formatDateTime(b.scheduledAppointmentAt!),
                        ),
                      if (b.inspectionFee != null)
                        _detailRow(
                          'Inspection Fee',
                          b.inspectionFeeApprovedAt != null
                              ? 'NPR ${b.inspectionFee} (Approved)'
                              : 'NPR ${b.inspectionFee} (Pending approval)',
                        ),
                      if (b.description.trim().isNotEmpty)
                        _detailRow('Problem Description', b.description),
                      if (b.customerNotes.trim().isNotEmpty)
                        _detailRow('Important Notes', b.customerNotes),
                      if (b.inspectionNotes.isNotEmpty)
                        _detailRow('Inspection Notes', b.inspectionNotes),
                      if (b.resolutionNote.isNotEmpty)
                        _detailRow('Admin Resolution', b.resolutionNote),
                      if (b.serviceLatitude != null &&
                          b.serviceLongitude != null) ...[
                        const SizedBox(height: 6),
                        BookingMapWidget(
                          latitude: b.serviceLatitude!,
                          longitude: b.serviceLongitude!,
                          interactive: false,
                          height: 170,
                        ),
                      ],
                    ],
                  ),
                ),

                if (b.customerPhotos.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  CustomerProblemPhotosSection(photos: b.customerPhotos),
                ],

                if (!b.isManaged &&
                    b.inspectionFee != null &&
                    b.inspectionFeeApprovedAt == null &&
                    {'TECHNICIAN_ASSIGNED', 'TECHNICIAN_ACCEPTED', 'ACCEPTED', 'INSPECTION_SCHEDULED'}
                        .contains(b.status)) ...[
                  const SizedBox(height: AppSpacing.md),
                  GharSewaButton(
                    label: 'Approve Inspection Fee (NPR ${b.inspectionFee})',
                    icon: Icons.check_circle_outline,
                    isLoading: _busy,
                    onPressed: () => _runAction(
                      () => ref
                          .read(customerRepositoryProvider)
                          .approveInspectionFee(b.id),
                      'Inspection fee approved.',
                    ),
                  ),
                ],
                // Direct Price Agreement Card (INSPECTION_FIRST)
                if (b.directAgreedPrice != null) ...[
                  const SizedBox(height: AppSpacing.lg),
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
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Direct Price Agreement',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      color: AppColors.hearth,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            AppStatusBadge(
                              status: b.directAgreementApprovedAt != null
                                  ? 'APPROVED'
                                  : 'PENDING',
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Proposed Price: NPR ${b.directAgreedPrice}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppColors.accent,
                          ),
                        ),
                        if (b.directAgreementDescription.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(b.directAgreementDescription),
                        ],
                        if (!b.isManaged &&
                            b.status == 'INSPECTION_COMPLETED' &&
                            b.directAgreementApprovedAt == null) ...[
                          const SizedBox(height: AppSpacing.md),
                          GharSewaButton(
                            label: 'Approve Direct Price (NPR ${b.directAgreedPrice})',
                            isLoading: _busy,
                            onPressed: () => _runAction(
                              () => ref
                                  .read(customerRepositoryProvider)
                                  .approveDirectAgreement(b.id),
                              'Direct price approved! Booking confirmed.',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                if (b.beforePhotos.isNotEmpty ||
                    b.afterPhotos.isNotEmpty ||
                    b.status == 'IN_PROGRESS' ||
                    b.status == 'WORK_SUBMITTED' ||
                    b.status == 'AWAITING_PAYMENT' ||
                    b.status == 'COMPLETED' ||
                    b.status == 'DISPUTED') ...[
                  const SizedBox(height: AppSpacing.xl),
                  BookingPhotosSection(
                    beforePhotos: b.beforePhotos,
                    afterPhotos: b.afterPhotos,
                    canUpload: false,
                  ),
                ],

                // Payment & Receipt Section
                if ((b.status == 'AWAITING_PAYMENT' || b.status == 'CONFIRMED') || b.paymentSummary != null) ...[
                  const SizedBox(height: AppSpacing.xl),
                  Text('Payment', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: b.paymentSummary?.status == 'PAID'
                            ? AppColors.success.withValues(alpha: 0.35)
                            : AppColors.borderSoft,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              b.paymentSummary?.status == 'PAID'
                                  ? 'Payment Receipt'
                                  : 'Online Payment',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: AppColors.hearth,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            AppStatusBadge(
                              status: b.paymentSummary?.status ?? 'PENDING',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _detailRow('Booking Ref', _shortRef(b.id)),
                        _detailRow('Service', b.serviceName),
                        _detailRow(
                          b.paymentSummary?.status == 'PAID'
                              ? 'Amount Paid'
                              : 'Amount to Pay',
                          'NPR ${b.paymentSummary?.amount ?? b.finalPrice ?? '0.00'}',
                        ),
                        _detailRow(
                          'Payment Method',
                          b.paymentSummary?.methodLabel ?? 'Demo Payment (Online)',
                        ),
                        if ((b.paymentSummary?.transactionReference ?? '').isNotEmpty)
                          _detailRow(
                            'Transaction Ref',
                            b.paymentSummary!.transactionReference,
                          ),
                        if ((b.paymentSummary?.paidAt ?? '').isNotEmpty)
                          _detailRow(
                            'Payment Date',
                            _formatDateTime(b.paymentSummary!.paidAt!),
                          ),
                        if ((b.paymentSummary?.failureReason ?? '').isNotEmpty)
                          _detailRow(
                            'Note',
                            b.paymentSummary!.failureReason,
                          ),
                        if ((b.paymentSummary?.receiptUrl ?? '').isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Uploaded Receipt',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.hearth,
                                ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              b.paymentSummary!.receiptUrl!,
                              height: 160,
                              width: double.infinity,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Padding(
                                padding: EdgeInsets.all(8),
                                child: Text('Receipt image unavailable.'),
                              ),
                            ),
                          ),
                        ],
                        if (b.isManaged &&
                            b.status == 'AWAITING_PAYMENT' &&
                            (platformConfig.paymentInstructions.isNotEmpty ||
                                (platformConfig.paymentQrUrl ?? '').isNotEmpty)) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.warningSoft.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.warning.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Payment Instructions & QR Code',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.hearth,
                                  ),
                                ),
                                if ((platformConfig.paymentQrUrl ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Center(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.network(
                                        platformConfig.paymentQrUrl!,
                                        height: 180,
                                        width: 180,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, _, _) => const Padding(
                                          padding: EdgeInsets.all(16),
                                          child: Text('QR image unavailable right now.'),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                if (platformConfig.paymentInstructions.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    platformConfig.paymentInstructions,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.hearth,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                GharSewaButton(
                                  label: 'Share Payment Screenshot on WhatsApp',
                                  icon: Icons.chat_outlined,
                                  onPressed: () => SupportContactLauncher.openWhatsApp(
                                    whatsappNumber: platformConfig.supportWhatsapp,
                                    message:
                                        'Namaste GHARSEWA Support, I am sharing my payment confirmation for Booking ${_shortRef(b.id)} (${b.serviceName}).',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (b.status == 'AWAITING_PAYMENT') ...[
                          const SizedBox(height: AppSpacing.sm),
                          GharSewaButton(
                            label: 'Pay Now (eSewa / Khalti / Bank)',
                            icon: Icons.payment_rounded,
                            isLoading: _busy,
                            onPressed: () async {
                              final paid = await Navigator.of(context).push<bool>(
                                MaterialPageRoute<bool>(
                                  builder: (_) => OnlinePaymentScreen(
                                    bookingId: b.id,
                                    initialBooking: b,
                                  ),
                                ),
                              );
                              if (paid == true && mounted) {
                                await _refreshAll();
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                // Price Estimates Breakdown Section
                const SizedBox(height: AppSpacing.xl),
                Text('Price Estimates', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                quotesAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (err, _) => Text('Error loading price estimates: $err'),
                  data: (quotes) {
                    if (quotes.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'No price estimates received yet.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      );
                    }
                    final latestId = quotes.first.id;
                    return Column(
                      children: quotes
                          .map(
                            (q) => Padding(
                              padding: const EdgeInsets.only(bottom: AppSpacing.md),
                              child: Container(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.borderSoft),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            q.id == latestId && quotes.length > 1
                                                ? 'Price Estimate v${q.version} (Latest)'
                                                : 'Price Estimate v${q.version}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium
                                                ?.copyWith(
                                                  color: AppColors.hearth,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        AppStatusBadge(status: q.status),
                                      ],
                                    ),
                                    if (q.items.isNotEmpty) ...[
                                      const SizedBox(height: AppSpacing.sm),
                                      for (final item in q.items)
                                        Container(
                                          width: double.infinity,
                                          margin: const EdgeInsets.only(bottom: 6),
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: AppColors.surfaceSoft,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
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
                                              if (item.description.trim().isNotEmpty)
                                                Padding(
                                                  padding: const EdgeInsets.only(top: 2),
                                                  child: Text(
                                                    item.description,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: AppColors.textSecondary,
                                                    ),
                                                  ),
                                                ),
                                              Padding(
                                                padding: const EdgeInsets.only(top: 2),
                                                child: Text(
                                                  'Qty ${item.quantityDisplay} × NPR ${item.unitPrice}',
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    color: AppColors.textSubtle,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                    if (q.description.isNotEmpty) ...[
                                      const SizedBox(height: AppSpacing.sm),
                                      Text(q.description),
                                    ],
                                    if (q.validUntil.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        'Estimate Validity: ${_formatDateTime(q.validUntil)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSubtle,
                                        ),
                                      ),
                                    ],
                                    const Divider(
                                      height: AppSpacing.lg,
                                      color: AppColors.borderSoft,
                                    ),
                                    _costRow('Labour Charge', q.labourCost),
                                    _costRow('Material Cost', q.materialCost),
                                    _costRow(
                                      q.additionalChargeDescription.isNotEmpty
                                          ? 'Additional (${q.additionalChargeDescription})'
                                          : 'Additional Charges',
                                      q.additionalCost,
                                    ),
                                    const Divider(
                                      height: AppSpacing.md,
                                      color: AppColors.borderSoft,
                                    ),
                                    _costRow(
                                      'Estimated Amount',
                                      q.totalAmount,
                                      bold: true,
                                    ),
                                    if (q.customerResponseAt != null) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        'Recorded ${q.status.toLowerCase()} on ${_formatDateTime(q.customerResponseAt!)}${q.approvalChannel.isNotEmpty ? ' via ${q.approvalChannel}' : ''}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.success,
                                        ),
                                      ),
                                    ],
                                    if (!b.isManaged &&
                                        q.status == 'PENDING' &&
                                        (b.status == 'QUOTATION_SENT' ||
                                            b.status == 'AWAITING_CUSTOMER_APPROVAL')) ...[
                                      const SizedBox(height: AppSpacing.md),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: GharSewaButton(
                                              label: 'Decline Price Estimate',
                                              variant:
                                                  GharSewaButtonVariant.danger,
                                              isLoading: _busy,
                                              onPressed: () async {
                                                final reason =
                                                    await _showReasonSheet(
                                                  title: 'Decline Price Estimate',
                                                  subtitle:
                                                      'Tell the technician what needs adjustment (optional).',
                                                  hint:
                                                      'e.g. Material cost seems higher than expected',
                                                  submitLabel: 'Confirm Decline',
                                                  requiredReason: false,
                                                );
                                                if (reason != null) {
                                                  await _runAction(
                                                    () => ref
                                                        .read(
                                                          customerRepositoryProvider,
                                                        )
                                                        .rejectQuotation(
                                                          b.id,
                                                          q.id,
                                                          reason,
                                                        ),
                                                    'Price estimate declined. Technician can send an updated price estimate.',
                                                  );
                                                }
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: AppSpacing.md),
                                          Expanded(
                                            child: GharSewaButton(
                                              label: 'Accept Price Estimate',
                                              isLoading: _busy,
                                              onPressed: () => _runAction(
                                                () => ref
                                                    .read(
                                                      customerRepositoryProvider,
                                                    )
                                                    .approveQuotation(
                                                      b.id,
                                                      q.id,
                                                    ),
                                                'Price estimate approved! Booking confirmed.',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    );
                  },
                ),

                // Customer Workflow Actions
                const SizedBox(height: AppSpacing.md),
                if (b.status == 'WORK_SUBMITTED') ...[
                  GharSewaButton(
                    label: 'Confirm Work & Proceed to Payment',
                    isLoading: _busy,
                    onPressed: () => _runAction(
                      () => ref
                          .read(customerRepositoryProvider)
                          .confirmCompletion(b.id),
                      'Work confirmed! Proceed with online payment below.',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  GharSewaButton(
                    label: 'Request Rework',
                    variant: GharSewaButtonVariant.danger,
                    isLoading: _busy,
                    onPressed: () async {
                      final reason = await _showReasonSheet(
                        title: 'Request Rework',
                        subtitle:
                            'Describe what still needs to be fixed so Support and the technician can address it.',
                        hint: 'e.g. Joint is still dripping slightly',
                        submitLabel: 'Submit Rework Request',
                      );
                      if (reason != null && reason.isNotEmpty) {
                        await _runAction(
                          () => ref
                              .read(customerRepositoryProvider)
                              .rejectWork(b.id, reason),
                          'Rework request recorded.',
                        );
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (b.status == 'COMPLETED' && b.customerConfirmedAt != null) ...[
                  GharSewaButton(
                    label: 'Rate & Review Technician',
                    icon: Icons.star_outline_rounded,
                    isLoading: _busy,
                    onPressed: _showReviewDialog,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Row(
                  children: [
                    if (!b.isManaged && isCancellable) ...[
                      Expanded(
                        child: GharSewaButton(
                          label: 'Cancel Booking',
                          variant: GharSewaButtonVariant.danger,
                          isLoading: _busy,
                          onPressed: () async {
                            final reason = await _showReasonSheet(
                              title: 'Cancel this booking?',
                              subtitle:
                                  '${_shortRef(b.id)} — Tell us why you are cancelling. This cannot be undone.',
                              hint: 'e.g. booked by mistake',
                              submitLabel: 'Confirm Cancellation',
                            );
                            if (reason != null && reason.isNotEmpty) {
                              await _runAction(
                                () => ref
                                    .read(customerRepositoryProvider)
                                    .cancelBooking(b.id, reason),
                                'Booking cancelled.',
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Expanded(
                      child: GharSewaButton(
                        label: 'Contact Support',
                        variant: GharSewaButtonVariant.outlined,
                        icon: Icons.support_agent_outlined,
                        isLoading: _busy,
                        onPressed: () => _showSupportOptionsSheet(b),
                      ),
                    ),
                  ],
                ),
                if (!b.isManaged && canDispute) ...[
                  const SizedBox(height: AppSpacing.md),
                  GharSewaButton(
                    label: 'Raise Dispute',
                    variant: GharSewaButtonVariant.danger,
                    isLoading: _busy,
                    onPressed: () async {
                      final reason = await _showReasonSheet(
                        title: 'Raise booking dispute',
                        subtitle:
                            'Describe the issue for GHARSEWA admin mediation.',
                        hint: 'Explain what went wrong with the service or price...',
                        submitLabel: 'Submit Dispute',
                      );
                      if (reason != null && reason.isNotEmpty) {
                        await _runAction(
                          () => ref
                              .read(customerRepositoryProvider)
                              .disputeBooking(b.id, reason),
                          'Dispute raised. GHARSEWA admin will review.',
                        );
                      }
                    },
                  ),
                ],

                // Activity Audit History
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Activity History',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                historyAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (err, _) => Text('Failed to load history: $err'),
                  data: (logs) => Column(
                    children: logs
                        .map(
                          (log) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primarySoft,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.history_rounded,
                                    size: 15,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        log.action.replaceAll('_', ' '),
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.hearth,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        log.note.isNotEmpty
                                            ? log.note
                                            : log.toStatus,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                      if ((log.decisionMakerName ?? '').isNotEmpty ||
                                          (log.recordedByName ?? '').isNotEmpty ||
                                          log.communicationChannel.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            if ((log.decisionMakerName ?? '').isNotEmpty)
                                              Text(
                                                'Decision: ${log.decisionMakerName}',
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                            if ((log.recordedByName ?? '').isNotEmpty)
                                              Text(
                                                'Recorded by: ${log.recordedByName}',
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  color: AppColors.textSubtle,
                                                ),
                                              ),
                                            if (log.communicationChannel.isNotEmpty)
                                              Text(
                                                'via ${log.communicationChannel}',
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
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSubtle,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.hearth,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _costRow(String label, String amount, {bool bold = false}) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      fontSize: bold ? 15 : 13.5,
      color: bold ? AppColors.primary : AppColors.textPrimary,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'NPR $amount',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}
