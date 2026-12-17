import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../customer/bookings/booking_detail_screen.dart';
import '../data/technician_repository.dart';
import 'create_price_estimate_screen.dart';

/// Separate full-screen review page where technicians verify every line item
/// and explicitly confirm before sending the Price Estimate to the customer.
class ReviewPriceEstimateScreen extends ConsumerStatefulWidget {
  const ReviewPriceEstimateScreen({super.key, required this.draft});

  final PriceEstimateDraft draft;

  @override
  ConsumerState<ReviewPriceEstimateScreen> createState() =>
      _ReviewPriceEstimateScreenState();
}

class _ReviewPriceEstimateScreenState
    extends ConsumerState<ReviewPriceEstimateScreen> {
  bool _submitting = false;
  String? _error;

  String _shortRef(String id) {
    final cleaned = id.replaceAll('-', '');
    if (cleaned.length <= 6) return '#${cleaned.toUpperCase()}';
    return '#${cleaned.substring(0, 6).toUpperCase()}';
  }

  Future<void> _confirmAndSend() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    final d = widget.draft;
    try {
      await ref.read(technicianRepositoryProvider).submitQuotation(
            d.booking.id,
            labourCost: d.labourCharge.toStringAsFixed(2),
            materialCost: d.materialsTotal.toStringAsFixed(2),
            additionalCost: d.additionalCharge.toStringAsFixed(2),
            additionalChargeDescription: d.additionalChargeDescription,
            items: d.items,
            description: d.message,
            validUntil: DateTime.now().add(Duration(hours: d.validHours)),
          );
      if (!mounted) return;
      ref.invalidate(bookingDetailProvider(d.booking.id));
      ref.invalidate(bookingQuotationsProvider(d.booking.id));
      ref.invalidate(bookingHistoryProvider(d.booking.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Price estimate sent to customer!')),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final b = d.booking;
    final customerName =
        b.customerName.trim().isNotEmpty ? b.customerName : 'Customer';
    final problemName =
        b.problemName.trim().isNotEmpty ? b.problemName : b.serviceName;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leadingWidth: 56,
        leading: const Center(child: GharSewaCircleBackButton()),
        title: const Text('Review Price Estimate'),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              children: [
                // Confirmation prompt banner
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Are you sure you want to send this price estimate to the customer?',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.hearth,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // Booking Information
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
                      const Text(
                        'PRICE ESTIMATE DETAILS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSubtle,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _row('Customer Name', customerName),
                      _row('Booking ID', _shortRef(b.id)),
                      _row('Service Type', b.serviceName),
                      _row('Problem Name', problemName),
                      _row('Estimate Validity', d.validityLabel, isLast: true),
                    ],
                  ),
                ),

                if (d.items.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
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
                        const Text(
                          'ITEMISED BREAKDOWN',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSubtle,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (int i = 0; i < d.items.length; i++) ...[
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      d.items[i].name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        color: AppColors.hearth,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'NPR ${d.items[i].total}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                              if (d.items[i].description.trim().isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  d.items[i].description,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 3),
                              Text(
                                'Qty: ${d.items[i].quantityDisplay} × Unit Price: NPR ${d.items[i].unitPrice}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSubtle,
                                ),
                              ),
                            ],
                          ),
                          if (i < d.items.length - 1)
                            const Divider(height: 16, color: AppColors.borderSoft),
                        ],
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: AppSpacing.md),

                // Totals & Message Summary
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
                      _row(
                        'Items Total',
                        'NPR ${d.materialsTotal.toStringAsFixed(2)}',
                      ),
                      _row(
                        'Labour Charges',
                        'NPR ${d.labourCharge.toStringAsFixed(2)}',
                      ),
                      _row(
                        'Additional Charges',
                        d.additionalChargeDescription.isNotEmpty
                            ? 'NPR ${d.additionalCharge.toStringAsFixed(2)} (${d.additionalChargeDescription})'
                            : 'NPR ${d.additionalCharge.toStringAsFixed(2)}',
                      ),
                      const Divider(height: 16, color: AppColors.borderSoft),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Final Estimated Amount',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.hearth,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'NPR ${d.finalAmount.toStringAsFixed(2)}',
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontFamily: AppFontFamily.display,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (d.message.isNotEmpty) ...[
                        const Divider(height: 18, color: AppColors.borderSoft),
                        const Text(
                          'MESSAGE FOR CUSTOMER',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSubtle,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          d.message,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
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
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.borderSoft)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GharSewaButton(
                      label: 'Go Back',
                      variant: GharSewaButtonVariant.outlined,
                      onPressed:
                          _submitting ? null : () => Navigator.of(context).pop(false),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: GharSewaButton(
                      label: 'Confirm & Send',
                      isLoading: _submitting,
                      onPressed: _confirmAndSend,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSubtle,
                fontWeight: FontWeight.w500,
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
