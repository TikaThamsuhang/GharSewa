import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/customer_repository.dart';
import '../models/customer_models.dart';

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
  ConsumerState<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends ConsumerState<BookingDetailScreen> {
  bool _busy = false;

  void _refreshAll() {
    ref.invalidate(bookingDetailProvider(widget.bookingId));
    ref.invalidate(bookingQuotationsProvider(widget.bookingId));
    ref.invalidate(bookingHistoryProvider(widget.bookingId));
  }

  Future<void> _runAction(Future<void> Function() action, String successMessage) async {
    setState(() => _busy = true);
    try {
      await action();
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(successMessage)));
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
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Submit'),
          ),
        ],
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
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final star = i + 1;
                  return IconButton(
                    onPressed: () => setDlgState(() => rating = star),
                    icon: Icon(
                      star <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                      color: AppColors.accent,
                      size: 32,
                    ),
                  );
                }),
              ),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Your feedback (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit Review')),
          ],
        ),
      ),
    );
    if (submitted == true) {
      await _runAction(
        () => ref.read(customerRepositoryProvider).submitReview(widget.bookingId, rating, commentCtrl.text.trim()),
        'Thank you for your review!',
      );
    }
  }

  Future<void> _showComplaintDialog() async {
    final subjectCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit Complaint'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: subjectCtrl, decoration: const InputDecoration(labelText: 'Subject')),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Details'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
        ],
      ),
    );
    if (ok == true && subjectCtrl.text.trim().isNotEmpty && descCtrl.text.trim().isNotEmpty) {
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

  @override
  Widget build(BuildContext context) {
    final bookingAsync = ref.watch(bookingDetailProvider(widget.bookingId));
    final quotesAsync = ref.watch(bookingQuotationsProvider(widget.bookingId));
    final historyAsync = ref.watch(bookingHistoryProvider(widget.bookingId));

    return Scaffold(
      appBar: AppBar(title: const Text('Booking Details')),
      body: bookingAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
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
            'ACCEPTED',
            'INSPECTION_SCHEDULED',
            'INSPECTION_COMPLETED',
            'QUOTATION_SENT',
            'QUOTATION_REJECTED',
            'CONFIRMED',
          }.contains(b.status);

          final canDispute =
              b.status == 'IN_PROGRESS' || (b.status == 'COMPLETED' && b.customerConfirmedAt == null);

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
                        Row(
                          children: [
                            Text('Technician: ${b.technicianName}', style: Theme.of(context).textTheme.bodyLarge),
                            if (b.technicianVerified) ...[
                              const SizedBox(width: 8),
                              const VerifiedBadge(),
                            ],
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text('Workflow: ${b.bookingType.replaceAll('_', ' ')}', style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: AppSpacing.xs),
                        Text('Address: ${b.address.label} — ${b.address.fullLine}', style: Theme.of(context).textTheme.bodyMedium),
                        const SizedBox(height: AppSpacing.sm),
                        Text(b.description, style: Theme.of(context).textTheme.bodyLarge),
                        if (b.finalPrice != null) ...[
                          const Divider(height: AppSpacing.xl),
                          Text(
                            'Confirmed Price: NPR ${b.finalPrice}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Direct Price Agreement Card (INSPECTION_FIRST)
                if (b.directAgreedPrice != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Direct Price Agreement', style: Theme.of(context).textTheme.titleMedium),
                              AppStatusBadge(
                                status: b.directAgreementApprovedAt != null ? 'APPROVED' : 'PENDING',
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Proposed Price: NPR ${b.directAgreedPrice}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.primary),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(b.directAgreementDescription),
                          if (b.status == 'INSPECTION_COMPLETED' && b.directAgreementApprovedAt == null) ...[
                            const SizedBox(height: AppSpacing.md),
                            GharSewaButton(
                              label: 'Approve Direct Price (NPR ${b.directAgreedPrice})',
                              isLoading: _busy,
                              onPressed: () => _runAction(
                                () => ref.read(customerRepositoryProvider).approveDirectAgreement(b.id),
                                'Direct price approved! Booking confirmed.',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],

                // Quotations Breakdown Section
                const SizedBox(height: AppSpacing.xl),
                Text('Quotations', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                quotesAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (err, _) => Text('Error loading quotations: $err'),
                  data: (quotes) {
                    if (quotes.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(AppSpacing.md),
                          child: Text('No quotations submitted yet.'),
                        ),
                      );
                    }
                    return Column(
                      children: quotes
                          .map(
                            (q) => Padding(
                              padding: const EdgeInsets.only(bottom: AppSpacing.md),
                              child: Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.lg),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('Quotation v${q.version}', style: Theme.of(context).textTheme.titleMedium),
                                          AppStatusBadge(status: q.status),
                                        ],
                                      ),
                                      const SizedBox(height: AppSpacing.sm),
                                      Text(q.description),
                                      const Divider(height: AppSpacing.lg),
                                      _costRow('Labour Cost', q.labourCost),
                                      _costRow('Material Cost', q.materialCost),
                                      _costRow('Additional Cost', q.additionalCost),
                                      const Divider(height: AppSpacing.md),
                                      _costRow('Total Amount', q.totalAmount, bold: true),
                                      if (q.status == 'PENDING' && b.status == 'QUOTATION_SENT') ...[
                                        const SizedBox(height: AppSpacing.md),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: GharSewaButton(
                                                label: 'Reject',
                                                variant: GharSewaButtonVariant.danger,
                                                isLoading: _busy,
                                                onPressed: () async {
                                                  final reason = await _promptText('Reject Quotation', 'Reason (optional)');
                                                  if (reason != null) {
                                                    await _runAction(
                                                      () => ref.read(customerRepositoryProvider).rejectQuotation(b.id, q.id, reason),
                                                      'Quotation rejected. Technician can submit a revised quote.',
                                                    );
                                                  }
                                                },
                                              ),
                                            ),
                                            const SizedBox(width: AppSpacing.md),
                                            Expanded(
                                              child: GharSewaButton(
                                                label: 'Approve',
                                                isLoading: _busy,
                                                onPressed: () => _runAction(
                                                  () => ref.read(customerRepositoryProvider).approveQuotation(b.id, q.id),
                                                  'Quotation approved! Booking confirmed.',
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
                            ),
                          )
                          .toList(),
                    );
                  },
                ),

                // Customer Actions
                const SizedBox(height: AppSpacing.lg),
                if (b.status == 'COMPLETED' && b.customerConfirmedAt == null) ...[
                  GharSewaButton(
                    label: 'Confirm Job Completion',
                    isLoading: _busy,
                    onPressed: () => _runAction(
                      () => ref.read(customerRepositoryProvider).confirmCompletion(b.id),
                      'Job completion confirmed!',
                    ),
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
                GharSewaButton(
                  label: 'Report Problem / Complaint',
                  variant: GharSewaButtonVariant.outlined,
                  isLoading: _busy,
                  onPressed: _showComplaintDialog,
                ),
                if (canDispute) ...[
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
                          'Dispute raised. GHARSEWA admin will review.',
                        );
                      }
                    },
                  ),
                ],
                if (isCancellable) ...[
                  const SizedBox(height: AppSpacing.md),
                  GharSewaButton(
                    label: 'Cancel Booking',
                    variant: GharSewaButtonVariant.danger,
                    isLoading: _busy,
                    onPressed: () async {
                      final reason = await _promptText('Cancel Booking', 'Reason for cancellation');
                      if (reason != null && reason.isNotEmpty) {
                        await _runAction(
                          () => ref.read(customerRepositoryProvider).cancelBooking(b.id, reason),
                          'Booking cancelled.',
                        );
                      }
                    },
                  ),
                ],

                // Activity Audit History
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

  Widget _costRow(String label, String amount, {bool bold = false}) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      fontSize: bold ? 15 : 14,
      color: bold ? AppColors.primary : AppColors.textPrimary,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text('NPR $amount', style: style),
        ],
      ),
    );
  }
}
