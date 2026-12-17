import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

/// Colour-coded pill badge for booking, quotation, and verification statuses.
class AppStatusBadge extends StatelessWidget {
  const AppStatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = _styleFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  static (Color, Color, String) _styleFor(String raw) {
    final normalized = raw.toUpperCase();
    return switch (normalized) {
      'QUOTATION_SENT' => (
          AppColors.warningSoft,
          AppColors.warning,
          'PRICE ESTIMATE SENT',
        ),
      'ESTIMATE_RECEIVED' => (
          AppColors.infoSoft,
          AppColors.info,
          'ESTIMATE RECEIVED',
        ),
      'AWAITING_CUSTOMER_APPROVAL' => (
          AppColors.warningSoft,
          AppColors.warning,
          'AWAITING APPROVAL',
        ),
      'QUOTATION_REJECTED' => (
          AppColors.errorSoft,
          AppColors.error,
          'PRICE ESTIMATE DECLINED',
        ),
      'VERIFIED' || 'CONFIRMED' || 'COMPLETED' || 'APPROVED' || 'PAID' || 'AVAILABLE' => (
          AppColors.successSoft,
          AppColors.success,
          normalized.replaceAll('_', ' '),
        ),
      'IN_PROGRESS' ||
      'ACCEPTED' ||
      'TECHNICIAN_ACCEPTED' ||
      'INSPECTION_COMPLETED' ||
      'WORK_SUBMITTED' ||
      'PROCESSING' ||
      'INCLUDED_IN_PAYOUT' => (
          AppColors.infoSoft,
          AppColors.info,
          normalized == 'WORK_SUBMITTED'
              ? 'WORK SUBMITTED'
              : normalized.replaceAll('_', ' '),
        ),
      'REJECTED' ||
      'CANCELLED' ||
      'DISPUTED' ||
      'SUSPENDED' ||
      'EXPIRED' ||
      'FAILED' ||
      'WORK_REJECTED' ||
      'REVERSED' ||
      'REFUND_REQUIRED' ||
      'REFUNDED' => (
          AppColors.errorSoft,
          AppColors.error,
          normalized.replaceAll('_', ' '),
        ),
      'DRAFT' || 'SUPERSEDED' || 'ON_HOLD' => (
          AppColors.surfaceSoft,
          AppColors.textSecondary,
          normalized.replaceAll('_', ' '),
        ),
      _ => (
          AppColors.warningSoft,
          AppColors.warning,
          normalized.replaceAll('_', ' '),
        ),
    };
  }
}

/// Trust badge shown next to admin-verified technicians.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.successSoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_rounded, size: 14, color: AppColors.success),
          SizedBox(width: 4),
          Text(
            'Verified',
            style: TextStyle(
              color: AppColors.success,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
