import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../customer/bookings/booking_detail_screen.dart';
import '../../customer/models/customer_models.dart';
import 'review_price_estimate_screen.dart';

/// Immutable draft passed between CreatePriceEstimateScreen and ReviewPriceEstimateScreen.
class PriceEstimateDraft {
  const PriceEstimateDraft({
    required this.booking,
    required this.items,
    required this.labourCharge,
    required this.additionalCharge,
    required this.additionalChargeDescription,
    required this.materialsTotal,
    required this.finalAmount,
    required this.validHours,
    required this.message,
  });

  final BookingModel booking;
  final List<QuotationItemModel> items;
  final double labourCharge;
  final double additionalCharge;
  final String additionalChargeDescription;
  final double materialsTotal;
  final double finalAmount;
  final int validHours;
  final String message;

  String get validityLabel => switch (validHours) {
        24 => '24 hours',
        72 => '3 days (72 hours)',
        _ => '48 hours',
      };
}

class _EstimateItemControllers {
  final nameCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final unitCtrl = TextEditingController(text: 'pcs');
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
    unitCtrl.dispose();
    unitPriceCtrl.dispose();
  }
}

/// Dedicated full-screen page where technicians build an itemised Price Estimate.
class CreatePriceEstimateScreen extends ConsumerStatefulWidget {
  const CreatePriceEstimateScreen({
    super.key,
    required this.bookingId,
    this.initialBooking,
  });

  final String bookingId;
  final BookingModel? initialBooking;

  @override
  ConsumerState<CreatePriceEstimateScreen> createState() =>
      _CreatePriceEstimateScreenState();
}

class _CreatePriceEstimateScreenState
    extends ConsumerState<CreatePriceEstimateScreen> {
  final List<_EstimateItemControllers> _itemRows = [_EstimateItemControllers()];
  final _labourCtrl = TextEditingController(text: '0');
  final _additionalCtrl = TextEditingController(text: '0');
  final _additionalDescCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  int _validHours = 48;
  String? _error;

  @override
  void dispose() {
    for (final row in _itemRows) {
      row.dispose();
    }
    _labourCtrl.dispose();
    _additionalCtrl.dispose();
    _additionalDescCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  double get _itemsSubtotal => _itemRows.fold(0.0, (sum, r) => sum + r.lineTotal);

  double get _labourAmount {
    final v = double.tryParse(
      _labourCtrl.text.trim().isEmpty ? '0' : _labourCtrl.text.trim(),
    );
    return (v != null && v >= 0) ? v : 0;
  }

  double get _additionalAmount {
    final v = double.tryParse(
      _additionalCtrl.text.trim().isEmpty ? '0' : _additionalCtrl.text.trim(),
    );
    return (v != null && v >= 0) ? v : 0;
  }

  double get _grandTotal => _itemsSubtotal + _labourAmount + _additionalAmount;

  String _shortRef(String id) {
    final cleaned = id.replaceAll('-', '');
    if (cleaned.length <= 6) return '#${cleaned.toUpperCase()}';
    return '#${cleaned.substring(0, 6).toUpperCase()}';
  }

  Future<void> _openReviewPage(BookingModel booking) async {
    final builtItems = <QuotationItemModel>[];

    for (int i = 0; i < _itemRows.length; i++) {
      final row = _itemRows[i];
      final name = row.nameCtrl.text.trim();
      final desc = row.descCtrl.text.trim();
      final unit = row.unitCtrl.text.trim();
      final qtyRaw = row.qtyCtrl.text.trim();
      final priceRaw = row.unitPriceCtrl.text.trim();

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
      final price = double.tryParse(priceRaw.isEmpty ? '0' : priceRaw);
      if (price == null || price < 0) {
        setState(() => _error = 'Unit price for "$name" must be 0 or higher.');
        return;
      }

      final lineTotal = qty * price;
      builtItems.add(
        QuotationItemModel(
          name: name,
          description: desc,
          quantity: qty,
          unit: unit,
          unitPrice: price.toStringAsFixed(2),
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
      setState(() => _error = 'Additional charges must be 0 or higher.');
      return;
    }

    final materialsTotal = builtItems.fold<double>(
      0.0,
      (sum, item) => sum + (double.tryParse(item.total) ?? 0),
    );
    final finalAmount = materialsTotal + labour + additional;

    if (finalAmount <= 0) {
      setState(
        () => _error =
            'Add at least one item or enter a labour/additional charge above NPR 0.',
      );
      return;
    }

    setState(() => _error = null);

    final draft = PriceEstimateDraft(
      booking: booking,
      items: builtItems,
      labourCharge: labour,
      additionalCharge: additional,
      additionalChargeDescription: _additionalDescCtrl.text.trim(),
      materialsTotal: materialsTotal,
      finalAmount: finalAmount,
      validHours: _validHours,
      message: _messageCtrl.text.trim(),
    );

    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ReviewPriceEstimateScreen(draft: draft),
      ),
    );

    if (submitted == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookingAsync = widget.initialBooking != null
        ? AsyncValue.data(widget.initialBooking!)
        : ref.watch(bookingDetailProvider(widget.bookingId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leadingWidth: 56,
        leading: const Center(child: GharSewaCircleBackButton()),
        title: const Text('Create Price Estimate'),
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
          final isRevision = booking.status == 'QUOTATION_REJECTED';
          final customerName = booking.customerName.trim().isNotEmpty
              ? booking.customerName
              : 'Customer';
          final problemName = booking.problemName.trim().isNotEmpty
              ? booking.problemName
              : booking.serviceName;

          return Column(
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
                    if (isRevision) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.warningSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Creating an Updated Price Estimate after the previous estimate was declined.',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.warning,
                          ),
                        ),
                      ),
                    ],

                    // Section 1: Booking Information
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
                            'BOOKING INFORMATION',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSubtle,
                              letterSpacing: 0.7,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _infoRow('Customer Name', customerName),
                          _infoRow('Booking ID', _shortRef(booking.id)),
                          _infoRow('Service Type', booking.serviceName),
                          _infoRow('Problem Name', problemName, isLast: true),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // Section 2: Itemised Price Breakdown
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Itemised Price Breakdown',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => setState(
                            () => _itemRows.add(_EstimateItemControllers()),
                          ),
                          icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                          label: const Text('Add Item'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (int i = 0; i < _itemRows.length; i++)
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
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
                                      fontSize: 14,
                                      color: AppColors.hearth,
                                    ),
                                  ),
                                ),
                                if (_itemRows.length > 1)
                                  TextButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        final removed = _itemRows.removeAt(i);
                                        removed.dispose();
                                      });
                                    },
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.error,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                                    label: const Text('Remove'),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _itemRows[i].nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Item Name',
                                hintText: 'e.g., PVC Pipe, Connector, MCB Switch',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _itemRows[i].descCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Item Description (optional)',
                                hintText: 'Brand, size, or specification',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _itemRows[i].qtyCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Quantity',
                                    ),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _itemRows[i].unitCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Unit',
                                      hintText: 'pcs, ft, m',
                                    ),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 2,
                                  child: TextField(
                                    controller: _itemRows[i].unitPriceCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Unit Price (NPR)',
                                    ),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                'Item Total: NPR ${_itemRows[i].lineTotal.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: AppSpacing.sm),

                    // Section 3: Additional Charges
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
                          Text(
                            'Additional Charges',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _labourCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Labour / Service Charge (NPR)',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _additionalCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Additional Charges (NPR, optional)',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _additionalDescCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Additional Charge Description (optional)',
                              hintText: 'e.g., Emergency callout, ladder rental',
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // Section 4: Estimate Validity & Optional Message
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
                          Text(
                            'Estimate Validity & Message',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            initialValue: _validHours,
                            decoration: const InputDecoration(
                              labelText: 'Estimate Validity',
                            ),
                            items: const [
                              DropdownMenuItem(value: 24, child: Text('24 hours')),
                              DropdownMenuItem(value: 48, child: Text('48 hours')),
                              DropdownMenuItem(value: 72, child: Text('3 days')),
                            ],
                            onChanged: (v) => setState(() => _validHours = v ?? 48),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Customer can accept or decline this price estimate within $_validHours hours.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSubtle,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _messageCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Optional Message for Customer',
                              hintText: 'Any extra notes or explanation (can be left blank)',
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // Section 5: Auto-calculated Totals Ledger
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'AUTOMATIC CALCULATION',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                              letterSpacing: 0.7,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _calcRow('Items Total', _itemsSubtotal),
                          _calcRow('Labour / Service Charge', _labourAmount),
                          _calcRow('Additional Charges', _additionalAmount),
                          const Divider(height: 14, color: AppColors.borderSoft),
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
                                  'NPR ${_grandTotal.toStringAsFixed(2)}',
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
                  child: GharSewaButton(
                    label: 'Review Price Estimate',
                    icon: Icons.fact_check_outlined,
                    onPressed: () => _openReviewPage(booking),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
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

  Widget _calcRow(String label, double amount) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'NPR ${amount.toStringAsFixed(2)}',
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
}
