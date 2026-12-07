import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Circular outlined back button consistent with Sajilo Sewa's calm header chrome.
class GharSewaCircleBackButton extends StatelessWidget {
  const GharSewaCircleBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, top: 6, bottom: 6),
      child: Material(
        color: AppColors.surface,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed ?? () => Navigator.of(context).maybePop(),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(
              Icons.chevron_left_rounded,
              color: AppColors.hearth,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}
