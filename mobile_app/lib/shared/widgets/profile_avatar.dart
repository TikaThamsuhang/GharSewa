import 'package:material_ui/material_ui.dart';

import '../../core/constants/api_constants.dart';
import '../../core/theme/app_colors.dart';

/// Circular user/technician profile avatar that displays a resolved network
/// photo when available and falls back cleanly to a default person icon.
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

  @override
  Widget build(BuildContext context) {
    final resolved = ApiConstants.resolveMediaUrl(photoUrl);
    final diameter = radius * 2;
    final defaultAvatar = Center(
      child: Icon(
        Icons.person_rounded,
        size: radius * 1.05,
        color: Colors.white,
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
              errorBuilder: (_, _, _) => defaultAvatar,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return defaultAvatar;
              },
            )
          : defaultAvatar,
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

/// Full-bleed rectangular photo presentation for technician cards and detail
/// pages. Centers and proportionally fills the frame (`BoxFit.cover`) without
/// stretching or empty letterboxing, falling back cleanly to initials when
/// no photo is uploaded yet.
class RectangularProfilePhoto extends StatelessWidget {
  const RectangularProfilePhoto({
    super.key,
    required this.name,
    this.photoUrl,
    this.borderRadius = 12,
    this.backgroundColor = AppColors.primarySoft,
    this.initialsSize = 22,
  });

  final String name;
  final String? photoUrl;
  final double borderRadius;
  final Color backgroundColor;
  final double initialsSize;

  @override
  Widget build(BuildContext context) {
    final resolved = ApiConstants.resolveMediaUrl(photoUrl);

    final fallback = ColoredBox(
      color: backgroundColor,
      child: Center(
        child: Container(
          padding: EdgeInsets.all(initialsSize * 0.6),
          decoration: const BoxDecoration(
            color: AppColors.hearth,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.person_rounded,
            size: initialsSize * 1.15,
            color: Colors.white,
          ),
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: resolved != null
          ? SizedBox.expand(
              child: Image.network(
                resolved,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (_, _, _) => fallback,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return fallback;
                },
              ),
            )
          : SizedBox.expand(child: fallback),
    );
  }
}
