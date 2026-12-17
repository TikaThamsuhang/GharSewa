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
import '../data/customer_repository.dart';
import '../models/customer_models.dart';
import 'booking_detail_screen.dart';
import 'bookings_list_screen.dart';

final paymentConfigProvider = FutureProvider.autoDispose<PaymentConfigModel>((ref) {
  return ref.watch(customerRepositoryProvider).fetchPaymentConfig();
});

/// Online payment checkout & verification screen supporting Demo Mode during
/// development while verifying every transaction strictly through the backend.
class OnlinePaymentScreen extends ConsumerStatefulWidget {
  const OnlinePaymentScreen({
    super.key,
    required this.bookingId,
    this.initialBooking,
  });

  final String bookingId;
  final BookingModel? initialBooking;

  @override
  ConsumerState<OnlinePaymentScreen> createState() =>
      _OnlinePaymentScreenState();
}

class _OnlinePaymentScreenState extends ConsumerState<OnlinePaymentScreen> {
  PaymentSummaryModel? _activeSession;
  OnlinePaymentVerificationResult? _verifiedResult;
  String? _selectedMethod;
  bool _busy = false;
  String? _error;

  String _shortRef(String id) {
    final cleaned = id.replaceAll('-', '');
    if (cleaned.length <= 6) return '#${cleaned.toUpperCase()}';
    return '#${cleaned.substring(0, 6).toUpperCase()}';
  }

  String _formatDateTime(String? iso) {
    if (iso == null || iso.trim().isEmpty) return 'Just now';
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

  Future<void> _initiateSession(BookingModel booking, String methodCode) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await ref
          .read(customerRepositoryProvider)
          .initiateOnlinePayment(
            booking.id,
            paymentMethod: methodCode,
            idempotencyKey: 'init-${booking.id}-${DateTime.now().microsecondsSinceEpoch}',
          );
      if (!mounted) return;
      setState(() {
        _activeSession = session;
        _busy = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  Future<void> _submitOutcome(
    BookingModel booking, {
    required String outcome,
    String failureReason = '',
  }) async {
    if (_busy || _activeSession == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    final txRef = _activeSession!.transactionReference;
    try {
      final res = await ref.read(customerRepositoryProvider).verifyOnlinePayment(
            booking.id,
            paymentMethod: _activeSession!.paymentMethod,
            transactionReference: txRef,
            outcome: outcome,
            amount: _activeSession!.amount,
            currency: _activeSession!.currency,
            failureReason: failureReason,
            idempotencyKey: 'verify-$txRef-$outcome',
          );
      if (!mounted) return;
      ref.invalidate(bookingDetailProvider(booking.id));
      ref.invalidate(bookingHistoryProvider(booking.id));
      ref.invalidate(customerBookingsProvider);

      if (res.payment.status == 'PAID') {
        setState(() {
          _verifiedResult = res;
          _activeSession = res.payment;
          _busy = false;
        });
      } else if (res.payment.status == 'CANCELLED') {
        setState(() {
          _activeSession = null;
          _busy = false;
          _error = 'Payment was cancelled. The booking remains awaiting payment.';
        });
      } else {
        setState(() {
          _activeSession = null;
          _busy = false;
          _error = res.payment.failureReason.isNotEmpty
              ? '${res.payment.failureReason} Booking remains incomplete — you can retry.'
              : 'Payment failed. Booking remains incomplete — you can retry.';
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookingAsync = widget.initialBooking != null
        ? AsyncValue.data(widget.initialBooking!)
        : ref.watch(bookingDetailProvider(widget.bookingId));
    final configAsync = ref.watch(paymentConfigProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leadingWidth: 56,
        leading: const Center(child: GharSewaCircleBackButton()),
        title: const Text('Online Payment'),
      ),
      body: bookingAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => AsyncStateView(
          icon: Icons.error_outline_rounded,
          isError: true,
          title: 'Could not load booking',
          message: err.toString(),
          onRetry: () => ref.invalidate(bookingDetailProvider(widget.bookingId)),
        ),
        data: (booking) {
          if (_verifiedResult != null) {
            return _buildSuccessReceipt(context, _verifiedResult!);
          }

          return configAsync.when(
            loading: () => const GharSewaLoadingView(),
            error: (err, _) => AsyncStateView(
              icon: Icons.wifi_off_rounded,
              isError: true,
              title: 'Could not load payment options',
              message: err.toString(),
              onRetry: () => ref.invalidate(paymentConfigProvider),
            ),
            data: (config) {
              final payableAmount = booking.finalPrice ?? '0.00';
              final methods = config.availableMethods;
              final activeMethodCode = _selectedMethod ??
                  (methods.isNotEmpty ? methods.first.code : 'DEMO');

              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                children: [
                  if (config.demoModeEnabled) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.warningSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.35),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.science_outlined,
                            color: AppColors.warning,
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Demo Mode – No Real Money Will Be Charged.',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: AppColors.hearth,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],

                  // Amount to Pay Card
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.hearth,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_shortRef(booking.id)} · ${booking.serviceName}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Amount to Pay: NPR $payableAmount',
                          style: const TextStyle(
                            fontFamily: AppFontFamily.display,
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          booking.isManaged
                              ? 'GHARSEWA Managed Coordination'
                              : 'Technician: ${booking.technicianName}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.md),

                  // Booking & Estimate Summary Card
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderSoft),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _row('Booking Reference', _shortRef(booking.id)),
                        _row('Service', booking.serviceName),
                        if (booking.problemName.trim().isNotEmpty)
                          _row('Problem', booking.problemName),
                        _row(
                          'Payment Method',
                          config.demoModeEnabled
                              ? '$activeMethodCode (Demo Simulation)'
                              : 'Not Configured',
                        ),
                        _row(
                          'Payment Status',
                          _activeSession?.status ??
                              booking.paymentSummary?.status ??
                              'PENDING',
                          isLast: true,
                        ),
                      ],
                    ),
                  ),

                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.errorSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.error,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                color: AppColors.error,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: AppSpacing.lg),

                  if (!config.demoModeEnabled) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderSoft),
                      ),
                      child: const Text(
                        'Demo payments are disabled in this environment. Real gateway credentials (eSewa / Khalti) must be configured on the backend to process production payments.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ] else if (_activeSession == null) ...[
                    if (methods.length > 1) ...[
                      Text(
                        'Select Payment Method (Demo Simulation)',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.hearth,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: methods.map((m) {
                          final selected = activeMethodCode == m.code;
                          return ChoiceChip(
                            label: Text(m.label),
                            selected: selected,
                            onSelected: _busy
                                ? null
                                : (_) => setState(() => _selectedMethod = m.code),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    GharSewaButton(
                      label: 'Start Demo Checkout',
                      icon: Icons.lock_outline_rounded,
                      isLoading: _busy,
                      onPressed: () => _initiateSession(booking, activeMethodCode),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.primary),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Demo Checkout Session',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: AppColors.hearth,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              AppStatusBadge(status: _activeSession!.status),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Transaction Reference: ${_activeSession!.transactionReference}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          GharSewaButton(
                            label: 'Confirm Demo Payment (Success)',
                            icon: Icons.check_circle_outline_rounded,
                            isLoading: _busy,
                            onPressed: () => _submitOutcome(
                              booking,
                              outcome: 'SUCCESS',
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          GharSewaButton(
                            label: 'Simulate Failed Payment',
                            variant: GharSewaButtonVariant.danger,
                            isLoading: _busy,
                            onPressed: () => _submitOutcome(
                              booking,
                              outcome: 'FAILED',
                              failureReason: 'Simulated Demo payment failure.',
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          GharSewaButton(
                            label: 'Cancel Payment',
                            variant: GharSewaButtonVariant.outlined,
                            isLoading: _busy,
                            onPressed: () => _submitOutcome(
                              booking,
                              outcome: 'CANCELLED',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSuccessReceipt(
    BuildContext context,
    OnlinePaymentVerificationResult result,
  ) {
    final p = result.payment;
    final b = result.booking;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const SizedBox(height: AppSpacing.md),
        Center(
          child: Container(
            width: 78,
            height: 78,
            decoration: const BoxDecoration(
              color: AppColors.successSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_rounded,
              color: AppColors.success,
              size: 40,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Payment Verified & Completed',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        Text(
          'Your booking is now marked COMPLETED and the technician has been notified.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderSoft),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'PAYMENT RECEIPT',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSubtle,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppStatusBadge(status: p.status),
                ],
              ),
              const SizedBox(height: 12),
              _row('Booking Reference', _shortRef(b.id)),
              _row('Amount Paid', '${p.currency} ${p.amount}'),
              _row('Payment Method', p.methodLabel),
              _row('Transaction Ref', p.transactionReference),
              _row('Paid At', _formatDateTime(p.paidAt), isLast: true),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        GharSewaButton(
          label: 'Back to Booking Details',
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }

  Widget _row(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSubtle,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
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
}
