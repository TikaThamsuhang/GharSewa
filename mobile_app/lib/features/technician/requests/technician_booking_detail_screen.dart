import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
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
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Back')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Submit')),
        ],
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

  @override
  Widget build(BuildContext context) {
    final bookingAsync = ref.watch(bookingDetailProvider(widget.bookingId));
    final quotesAsync = ref.watch(bookingQuotationsProvider(widget.bookingId));
    final historyAsync = ref.watch(bookingHistoryProvider(widget.bookingId));

    return Scaffold(
      appBar: AppBar(title: const Text('Manage Job')),
      body: bookingAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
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
            onRefresh: () async => _refreshAll(),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(b.serviceName, style: Theme.of(context).textTheme.headlineSmall),
                            ),
                            AppStatusBadge(status: b.status),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text('Address: ${b.address.label} — ${b.address.fullLine}', style: Theme.of(context).textTheme.bodyMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text('Workflow: ${b.bookingType.replaceAll('_', ' ')}', style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: AppSpacing.sm),
                        Text(b.description),
                        if (b.finalPrice != null) ...[
                          const Divider(height: AppSpacing.xl),
                          Text(
                            'Confirmed Price: NPR ${b.finalPrice}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.primary),
                          ),
                        ],
                      ],
                    ),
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
                Text('Quotations', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                quotesAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (err, _) => Text('Failed to load quotations: $err'),
                  data: (quotes) => quotes.isEmpty
                      ? const Text('No quotations submitted yet.')
                      : Column(
                          children: quotes
                              .map(
                                (q) => Padding(
                                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                                  child: Card(
                                    child: ListTile(
                                      title: Text('v${q.version} — NPR ${q.totalAmount}'),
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
                Text('Activity History', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                historyAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (err, _) => Text('Failed to load history: $err'),
                  data: (logs) => Column(
                    children: logs
                        .map(
                          (log) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.history_rounded, color: AppColors.primary),
                            title: Text(log.action.replaceAll('_', ' ')),
                            subtitle: Text(log.note.isNotEmpty ? log.note : log.toStatus),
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
}
