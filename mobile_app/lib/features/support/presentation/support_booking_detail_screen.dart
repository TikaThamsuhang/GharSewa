import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/booking_map_widget.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../customer/bookings/booking_detail_screen.dart';
import '../../customer/models/customer_models.dart';
import '../../technician/requests/create_price_estimate_screen.dart';
import '../data/support_admin_repository.dart';

class SupportBookingDetailScreen extends ConsumerStatefulWidget {
  const SupportBookingDetailScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<SupportBookingDetailScreen> createState() =>
      _SupportBookingDetailScreenState();
}

class _SupportBookingDetailScreenState
    extends ConsumerState<SupportBookingDetailScreen> {
  bool _busy = false;

  Future<void> _refreshAll() async {
    ref.invalidate(bookingDetailProvider(widget.bookingId));
    ref.invalidate(bookingQuotationsProvider(widget.bookingId));
    ref.invalidate(bookingHistoryProvider(widget.bookingId));
  }

  Future<void> _run(Future<void> Function() fn, String okMessage) async {
    setState(() => _busy = true);
    try {
      await fn();
      await _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(okMessage)));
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

  Future<void> _showAssignTechnicianSheet(BookingModel b) async {
    final options = await ref
        .read(supportAdminRepositoryProvider)
        .fetchEligibleTechnicians(b.id);
    if (!mounted) return;
    final reasonCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text('Assign / Replace Verified Technician',
                  style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: 8),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Assignment / Replacement Reason (Optional)',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (options.isEmpty)
                const Text('No verified technicians found.')
              else
                ...options.map(
                  (t) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: t.eligible ? AppColors.primary : AppColors.borderSoft,
                      ),
                    ),
                    child: ListTile(
                      title: Text('${t.fullName} (${t.phoneNumber})',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        t.eligible
                            ? 'Eligible • ${t.activeJobCount} active jobs • Rating ${t.averageRating}'
                            : 'Warnings: ${t.reasons.join(", ")}',
                        style: TextStyle(
                          color: t.eligible ? AppColors.success : AppColors.warning,
                        ),
                      ),
                      trailing: ElevatedButton(
                        onPressed: t.eligible
                            ? () {
                                Navigator.pop(ctx);
                                _run(
                                  () => ref
                                      .read(supportAdminRepositoryProvider)
                                      .assignTechnician(
                                        b.id,
                                        technicianId: t.id,
                                        reason: reasonCtrl.text.trim(),
                                      ),
                                  'Assigned ${t.fullName}.',
                                );
                              }
                            : null,
                        child: const Text('Assign'),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showEditBookingSheet(BookingModel b) async {
    final problemCtrl = TextEditingController(text: b.problemName);
    final notesCtrl = TextEditingController(text: b.customerNotes);
    final landmarkCtrl = TextEditingController(text: b.locationLandmark);
    final inspFeeCtrl = TextEditingController(text: b.inspectionFee ?? '');
    String urgency = b.urgency;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Edit Booking Details'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: problemCtrl,
                    decoration: const InputDecoration(labelText: 'Problem Name')),
                const SizedBox(height: 8),
                TextField(
                    controller: landmarkCtrl,
                    decoration: const InputDecoration(labelText: 'Landmark / Directions')),
                const SizedBox(height: 8),
                TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Customer Notes')),
                const SizedBox(height: 8),
                TextField(
                    controller: inspFeeCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Inspection Fee (NPR)')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: urgency,
                  decoration: const InputDecoration(labelText: 'Urgency'),
                  items: const [
                    DropdownMenuItem(value: 'LOW', child: Text('Low')),
                    DropdownMenuItem(value: 'NORMAL', child: Text('Normal')),
                    DropdownMenuItem(value: 'HIGH', child: Text('High')),
                    DropdownMenuItem(value: 'URGENT', child: Text('Urgent')),
                  ],
                  onChanged: (v) => setDlgState(() => urgency = v ?? b.urgency),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _run(
        () => ref.read(supportAdminRepositoryProvider).supportUpdateBooking(
              b.id,
              problemName: problemCtrl.text.trim(),
              customerNotes: notesCtrl.text.trim(),
              locationLandmark: landmarkCtrl.text.trim(),
              inspectionFee: inspFeeCtrl.text.trim(),
              urgency: urgency,
            ),
        'Booking details updated.',
      );
    }
  }

  Future<void> _showLogCommunicationDialog(BookingModel b) async {
    String channel = 'WHATSAPP';
    String party = 'CUSTOMER';
    final summaryCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Log WhatsApp / Phone Update'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: channel,
                  decoration: const InputDecoration(labelText: 'Channel'),
                  items: const [
                    DropdownMenuItem(value: 'WHATSAPP', child: Text('WhatsApp')),
                    DropdownMenuItem(value: 'PHONE', child: Text('Phone Call')),
                    DropdownMenuItem(value: 'SUPPORT_INTERNAL', child: Text('Internal Note')),
                  ],
                  onChanged: (v) => setDlgState(() => channel = v ?? 'WHATSAPP'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: party,
                  decoration: const InputDecoration(labelText: 'Party Contacted'),
                  items: const [
                    DropdownMenuItem(value: 'CUSTOMER', child: Text('Customer')),
                    DropdownMenuItem(value: 'TECHNICIAN', child: Text('Technician')),
                    DropdownMenuItem(value: 'BOTH', child: Text('Both')),
                  ],
                  onChanged: (v) => setDlgState(() => party = v ?? 'CUSTOMER'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: summaryCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Outcome Summary *',
                    hintText: 'e.g. Confirmed 2 PM arrival',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Notes (optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                if (summaryCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Save Record'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _run(
        () => ref.read(supportAdminRepositoryProvider).logCommunication(
              b.id,
              channel: channel,
              party: party,
              summary: summaryCtrl.text.trim(),
              notes: notesCtrl.text.trim(),
            ),
        'Communication record saved.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookingAsync = ref.watch(bookingDetailProvider(widget.bookingId));
    final quotesAsync = ref.watch(bookingQuotationsProvider(widget.bookingId));

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: const GharSewaCircleBackButton(),
        title: const Text('Coordinate Booking'),
      ),
      body: bookingAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => AsyncStateView(
          icon: Icons.error_outline,
          isError: true,
          title: 'Failed to load booking',
          message: err.toString(),
          onRetry: _refreshAll,
        ),
        data: (b) => RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refreshAll,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      b.serviceName,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  AppStatusBadge(status: b.status),
                ],
              ),
              const SizedBox(height: 8),
              Text('Customer: ${b.customerName} (${b.customerPhone})'),
              Text('Technician: ${b.technicianName.isNotEmpty ? b.technicianName : "Unassigned"}'),
              Text('Address: ${b.address.fullLine}'),
              if (b.locationLandmark.isNotEmpty) Text('Landmark: ${b.locationLandmark}'),
              if (b.problemName.isNotEmpty) Text('Problem: ${b.problemName}'),
              if (b.serviceLatitude != null && b.serviceLongitude != null) ...[
                const SizedBox(height: 10),
                BookingMapWidget(
                  latitude: b.serviceLatitude!,
                  longitude: b.serviceLongitude!,
                  interactive: false,
                  height: 160,
                ),
              ],
              const SizedBox(height: AppSpacing.md),

              // Coordination Actions
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _run(
                              () => ref.read(supportAdminRepositoryProvider).claimBooking(b.id, takeover: true),
                              'Booking claimed.',
                            ),
                    icon: const Icon(Icons.assignment_ind_outlined, size: 16),
                    label: const Text('Claim / Takeover'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _showLogCommunicationDialog(b),
                    icon: const Icon(Icons.call_outlined, size: 16),
                    label: const Text('Log Comms'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : () => _showEditBookingSheet(b),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit Details'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : () => _showAssignTechnicianSheet(b),
                    icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
                    label: Text(b.technicianName.isEmpty
                        ? 'Assign Technician'
                        : 'Replace Technician'),
                  ),
                  if (b.status == 'TECHNICIAN_ASSIGNED')
                    ElevatedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => ref
                                    .read(supportAdminRepositoryProvider)
                                    .recordTechAccept(b.id, note: 'Accepted via phone'),
                                'Recorded technician acceptance.',
                              ),
                      child: const Text('Record Tech Accept'),
                    ),
                  if (b.status == 'TECHNICIAN_ACCEPTED' || b.status == 'INSPECTION_COMPLETED')
                    ElevatedButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              final sent = await Navigator.of(context).push<bool>(
                                MaterialPageRoute<bool>(
                                  builder: (_) => CreatePriceEstimateScreen(
                                    bookingId: b.id,
                                    initialBooking: b,
                                  ),
                                ),
                              );
                              if (sent == true) _refreshAll();
                            },
                      child: const Text('Create Price Estimate'),
                    ),
                  if (b.status == 'TECHNICIAN_ACCEPTED' ||
                      b.status == 'AWAITING_CUSTOMER_APPROVAL' ||
                      b.status == 'QUOTATION_SENT')
                    ElevatedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => ref
                                    .read(supportAdminRepositoryProvider)
                                    .confirmAppointment(
                                      b.id,
                                      scheduledAt: DateTime.now().add(const Duration(hours: 3)),
                                      note: 'Confirmed with customer & technician',
                                    ),
                                'Appointment confirmed.',
                              ),
                      child: const Text('Confirm Appointment'),
                    ),
                  if (b.status != 'ON_HOLD' && b.status != 'COMPLETED' && b.status != 'CANCELLED')
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => ref
                                    .read(supportAdminRepositoryProvider)
                                    .holdBooking(b.id, 'Placed on hold by Support'),
                                'Booking placed on hold.',
                              ),
                      child: const Text('Place On Hold'),
                    ),
                  if (b.status == 'ON_HOLD')
                    ElevatedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                                () => ref.read(supportAdminRepositoryProvider).resumeBooking(b.id),
                                'Booking resumed.',
                              ),
                      child: const Text('Resume Hold'),
                    ),
                ],
              ),

              const SizedBox(height: AppSpacing.xl),
              Text('Price Estimates', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              quotesAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (err, _) => Text('Error: $err'),
                data: (quotes) => Column(
                  children: quotes
                      .map(
                        (q) => Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: AppColors.borderSoft),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Estimate v${q.version} — NPR ${q.totalAmount}',
                                        style: const TextStyle(fontWeight: FontWeight.w700)),
                                    AppStatusBadge(status: q.status),
                                  ],
                                ),
                                if (q.description.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(q.description),
                                ],
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    if (q.status == 'DRAFT' ||
                                        b.status == 'ESTIMATE_RECEIVED')
                                      ElevatedButton(
                                        onPressed: _busy
                                            ? null
                                            : () => _run(
                                                  () => ref
                                                      .read(supportAdminRepositoryProvider)
                                                      .sendQuotationToCustomer(b.id, q.id),
                                                  'Price Estimate sent to Customer.',
                                                ),
                                        child: const Text('Send to Customer'),
                                      ),
                                    if (q.status == 'PENDING') ...[
                                      OutlinedButton(
                                        onPressed: _busy
                                            ? null
                                            : () => _run(
                                                  () => ref
                                                      .read(supportAdminRepositoryProvider)
                                                      .recordOfflineQuotationApproval(
                                                        b.id,
                                                        q.id,
                                                        approvalChannel: 'WHATSAPP',
                                                        note: 'Customer approved via WhatsApp',
                                                      ),
                                                  'Recorded WhatsApp approval.',
                                                ),
                                        child: const Text('Approve (WhatsApp)'),
                                      ),
                                      OutlinedButton(
                                        onPressed: _busy
                                            ? null
                                            : () => _run(
                                                  () => ref
                                                      .read(supportAdminRepositoryProvider)
                                                      .recordOfflineQuotationApproval(
                                                        b.id,
                                                        q.id,
                                                        approvalChannel: 'PHONE',
                                                        note: 'Customer approved via Phone call',
                                                      ),
                                                  'Recorded Phone approval.',
                                                ),
                                        child: const Text('Approve (Phone)'),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (b.status == 'WORK_SUBMITTED')
                GharSewaButton(
                  label: 'Record Customer Work Review Confirmation',
                  isLoading: _busy,
                  onPressed: () => _run(
                    () => ref.read(supportAdminRepositoryProvider).confirmAppointment(
                          b.id,
                          scheduledAt: DateTime.now(),
                        ),
                    'Updated.',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
