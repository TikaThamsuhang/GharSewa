import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Returns a friendly human-readable label for a booking urgency level.
String urgencyLabel(String urgency) {
  return switch (urgency.toUpperCase()) {
    'LOW' => 'Low',
    'HIGH' => 'High',
    'URGENT' => 'Urgent',
    _ => 'Normal',
  };
}

/// Calm priority badge rendering Low, Normal, High, or Urgent urgency.
class UrgencyBadge extends StatelessWidget {
  const UrgencyBadge({super.key, required this.urgency, this.compact = false});

  final String urgency;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final key = urgency.toUpperCase();
    final (label, bg, fg) = switch (key) {
      'LOW' => ('Low', AppColors.surfaceSoft, AppColors.textSecondary),
      'HIGH' => ('High', AppColors.accentSoft, AppColors.accent),
      'URGENT' => ('Urgent', AppColors.errorSoft, AppColors.error),
      _ => ('Normal', AppColors.primarySoft, AppColors.primary),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: compact ? 10.5 : 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

/// Formats an optional ISO date/time string cleanly, falling back to `Not specified`.
String formatPreferredSchedule(String? iso) {
  if (iso == null || iso.trim().isEmpty) return 'Not specified';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return 'Not specified';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final m = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour >= 12 ? 'PM' : 'AM';
  return '${dt.day} ${months[dt.month - 1]} ${dt.year} • $h:$m $period';
}
