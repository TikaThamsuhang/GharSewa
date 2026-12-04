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
      'VERIFIED' || 'CONFIRMED' || 'COMPLETED' || 'APPROVED' || 'PAID' => (
          AppColors.successSoft,
          AppColors.success,
          normalized.replaceAll('_', ' '),
        ),
      'IN_PROGRESS' || 'ACCEPTED' || 'INSPECTION_COMPLETED' => (
          AppColors.infoSoft,
          AppColors.info,
          normalized.replaceAll('_', ' '),
        ),
      'REJECTED' || 'QUOTATION_REJECTED' || 'CANCELLED' || 'DISPUTED' || 'SUSPENDED' || 'EXPIRED' => (
          AppColors.errorSoft,
          AppColors.error,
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
