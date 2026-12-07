import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../customer/bookings/booking_detail_screen.dart';
import '../../customer/data/customer_repository.dart';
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

  void _refreshAll() {
    ref.invalidate(bookingDetailProvider(widget.bookingId));
    ref.invalidate(bookingQuotationsProvider(widget.bookingId));
    ref.invalidate(bookingHistoryProvider(widget.bookingId));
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

  Future<void> _showQuotationDialog() async {
    final labourCtrl = TextEditingController();
    final materialCtrl = TextEditingController(text: '0');
    final additionalCtrl = TextEditingController(text: '0');
    final descCtrl = TextEditingController();
    int validHours = 48;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final labour = double.tryParse(labourCtrl.text) ?? 0;
          final material = double.tryParse(materialCtrl.text) ?? 0;
          final extra = double.tryParse(additionalCtrl.text) ?? 0;
          final total = labour + material + extra;

          return AlertDialog(
            title: const Text('Submit Itemized Quotation'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: labourCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Labour Cost (NPR)'),
                    onChanged: (_) => setDlgState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: materialCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Material Cost (NPR)'),
                    onChanged: (_) => setDlgState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: additionalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Additional Cost (NPR)'),
                    onChanged: (_) => setDlgState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Total: NPR ${total.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<int>(
                    initialValue: validHours,
                    decoration: const InputDecoration(labelText: 'Valid For'),
                    items: const [
                      DropdownMenuItem(value: 24, child: Text('24 hours')),
                      DropdownMenuItem(value: 48, child: Text('48 hours')),
                      DropdownMenuItem(value: 72, child: Text('3 days')),
                    ],
                    onChanged: (v) => setDlgState(() => validHours = v ?? 48),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: descCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Work & Materials Breakdown'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send Quote')),
            ],
          );
        },
      ),
    );

    if (ok == true && descCtrl.text.trim().isNotEmpty) {
      await _runAction(
        () => ref.read(technicianRepositoryProvider).submitQuotation(
              widget.bookingId,
              labourCost: labourCtrl.text.trim().isEmpty ? '0' : labourCtrl.text.trim(),
              materialCost: materialCtrl.text.trim().isEmpty ? '0' : materialCtrl.text.trim(),
              additionalCost: additionalCtrl.text.trim().isEmpty ? '0' : additionalCtrl.text.trim(),
              description: descCtrl.text.trim(),
              validUntil: DateTime.now().add(Duration(hours: validHours)),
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
            onRefresh: () async => _refreshAll(),
            child: ListView(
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
                      Text(
                        b.serviceName,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontFamily: AppFontFamily.display,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Workflow: ${b.bookingType.replaceAll('_', ' ')}',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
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
                      if (b.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            b.description,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: AppColors.textSecondary,
                                  height: 1.45,
                                ),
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
                    onPressed: _showQuotationDialog,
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
                if (b.status == 'IN_PROGRESS') ...[
                  Row(
                    children: [
                      Expanded(
                        child: GharSewaButton(
                          label: 'Before Photo',
                          variant: GharSewaButtonVariant.outlined,
                          isLoading: _busy,
                          onPressed: () => _uploadPhoto('BEFORE_PHOTO'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: GharSewaButton(
                          label: 'After Photo',
                          variant: GharSewaButtonVariant.outlined,
                          isLoading: _busy,
                          onPressed: () => _uploadPhoto('AFTER_PHOTO'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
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
                                  child: Material(
                                    color: AppColors.surface,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      side: const BorderSide(color: AppColors.borderSoft),
                                    ),
                                    child: ListTile(
                                      title: Text(
                                        'v${q.version} — NPR ${q.totalAmount}',
                                        style: const TextStyle(fontWeight: FontWeight.w600),
                                      ),
                                      subtitle: Text(q.description),
                                      trailing: AppStatusBadge(status: q.status),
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
