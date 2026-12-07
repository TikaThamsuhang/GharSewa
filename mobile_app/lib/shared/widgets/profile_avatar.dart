import 'package:material_ui/material_ui.dart';

import '../../core/constants/api_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Circular user/technician profile avatar that displays a resolved network
/// photo when available and falls back cleanly to crisp monogram initials.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.radius = 28,
    this.backgroundColor = AppColors.hearth,
    this.onEditTap,
  });

  final String name;
  final String? photoUrl;
  final double radius;
  final Color backgroundColor;
  final VoidCallback? onEditTap;

  String _initials(String raw) {
    final parts = raw.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'GS';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final resolved = ApiConstants.resolveMediaUrl(photoUrl);
    final diameter = radius * 2;
    final initialsWidget = Center(
      child: Text(
        _initials(name),
        style: TextStyle(
          fontFamily: AppFontFamily.display,
          fontSize: radius * 0.62,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );

    final avatarCore = Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.borderSoft, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: resolved != null
          ? Image.network(
              resolved,
              fit: BoxFit.cover,
              width: diameter,
              height: diameter,
              errorBuilder: (_, _, _) => initialsWidget,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return initialsWidget;
              },
            )
          : initialsWidget,
    );

    if (onEditTap == null) {
      return avatarCore;
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onTap: onEditTap,
          child: avatarCore,
        ),
        Positioned(
          right: -2,
          bottom: -2,
          child: Material(
            color: AppColors.accent,
            shape: const CircleBorder(
              side: BorderSide(color: AppColors.surface, width: 2),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onEditTap,
              child: const Padding(
                padding: EdgeInsets.all(5),
                child: Icon(
                  Icons.camera_alt_rounded,
                  size: 13,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
